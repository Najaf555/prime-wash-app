import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../widget/cleaner_bottom_nav_bar.dart';
import 'cleaner_dashboard_view.dart';
import 'message_view.dart';
import 'inventory_view.dart';
import 'user_profile.dart';

class CleanerJobManagementView extends StatefulWidget {
  const CleanerJobManagementView({super.key});

  @override
  State<CleanerJobManagementView> createState() => _CleanerJobManagementViewState();
}

class _CleanerJobManagementViewState extends State<CleanerJobManagementView> {
  String? _currentUserId;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _getCurrentUser();
  }

  /// Get current cleaner information
  Future<void> _getCurrentUser() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        setState(() {
          _currentUserId = user.uid;
        });
        
        // Get cleaner details from Firestore
        final userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();
        
        if (userDoc.exists) {
          setState(() {
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      print('Error getting current user: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Text(
          'My Assigned Jobs',
          style: TextStyle(
            color: Color(0xFF444750),
            fontWeight: FontWeight.w600,
            fontSize: 20.sp,
          ),
        ),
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
      body: Stack(
        children: [
          _isLoading
              ? Center(child: CircularProgressIndicator())
              : _buildJobList(),
          // Bottom navigation
          Positioned(
            left: 19.w,
            right: 19.w,
            bottom: 8.h,
            child: CleanerBottomNavBar(
              selectedIndex: 1, // Jobs tab is selected
              onItemTapped: (index) {
                _navigateToScreen(index);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildJobList() {
    if (_currentUserId == null) {
      return Center(
        child: Text('Please log in to view your jobs'),
      );
    }

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('bookings')
          .where('cleaner_id', isEqualTo: _currentUserId)
          .where('status', whereIn: ['scheduled', 'assigned', 'in_progress', 'completed'])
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
                Text('Error loading jobs', style: TextStyle(fontSize: 16.sp, color: Colors.red)),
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
                  'No Jobs Assigned Yet',
                  style: TextStyle(fontSize: 18.sp, color: Colors.grey[600]),
                ),
                SizedBox(height: 8.h),
                Text(
                  'You\'ll see your assigned car wash jobs here',
                  style: TextStyle(fontSize: 14.sp, color: Colors.grey[500]),
                ),
                SizedBox(height: 24.h),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                  decoration: BoxDecoration(
                    color: Color(0xFF23A6B7).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20.r),
                    border: Border.all(color: Color(0xFF23A6B7).withOpacity(0.3)),
                  ),
                  child: Text(
                    'Jobs are assigned automatically when customers book',
                    style: TextStyle(fontSize: 12.sp, color: Color(0xFF23A6B7)),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          );
        }

        // Sort documents by date on client side
        final sortedDocs = List<QueryDocumentSnapshot>.from(docs);
        sortedDocs.sort((a, b) {
          final dateA = (a.data() as Map<String, dynamic>?)?['createdAt'] ?? '';
          final dateB = (b.data() as Map<String, dynamic>?)?['createdAt'] ?? '';
          return dateA.compareTo(dateB); // Ascending order (earliest first)
        });

        return ListView.builder(
          padding: EdgeInsets.all(16.w),
          itemCount: sortedDocs.length,
          itemBuilder: (context, index) {
            final booking = sortedDocs[index].data() as Map<String, dynamic>;
            return _buildJobCard(booking, sortedDocs[index].id);
          },
        );
      },
    );
  }

  Widget _buildJobCard(Map<String, dynamic> booking, String bookingId) {
    final status = booking['status'] ?? 'assigned';
    final packageName = booking['packageName'] ?? 'Car Wash Service';

    return Container(
      margin: EdgeInsets.only(bottom: 16.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          // Blue Package Name Header
          Container(
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              color: Color(0xFF23A6B7), // Blue color
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(16.r),
                topRight: Radius.circular(16.r),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.cleaning_services,
                  color: Colors.white,
                  size: 24.w,
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Text(
                    packageName, // Actual package name from booking
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 18.sp,
                    ),
                  ),
                ),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: Text(
                    _getStatusText(status),
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12.sp,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          
          // Job details
          Padding(
            padding: EdgeInsets.all(16.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Package and customer info
                Row(
                  children: [
                    Icon(Icons.cleaning_services, color: Color(0xFF23A6B7), size: 20.w),
                    SizedBox(width: 8.w),
                    Expanded(
                      child: FutureBuilder<DocumentSnapshot>(
                        future: FirebaseFirestore.instance
                            .collection('bookings')
                            .doc(bookingId)
                            .get(),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState == ConnectionState.waiting) {
                            return Text('Loading...', style: TextStyle(fontSize: 14.sp));
                          }
                          
                          final bookingData = snapshot.data?.data() as Map<String, dynamic>?;
                          final packageName = bookingData?['packageName'] ?? 'Car Wash Service';
                          
                          return Text(
                            packageName,
                            style: TextStyle(
                              fontSize: 16.sp,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF444750),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
                
                SizedBox(height: 12.h),
                
                // Customer details
                Row(
                  children: [
                    Icon(Icons.person, color: Colors.grey[600], size: 18.w),
                    SizedBox(width: 8.w),
                    Expanded(
                      child: FutureBuilder<DocumentSnapshot>(
                        future: FirebaseFirestore.instance
                            .collection('users')
                            .doc(booking['userId'])
                            .get(),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState == ConnectionState.waiting) {
                            return Text('Loading customer...', style: TextStyle(fontSize: 14.sp));
                          }
                          
                          final userData = snapshot.data?.data() as Map<String, dynamic>?;
                          final customerName = userData?['fullName'] ?? 'Unknown Customer';
                          final customerEmail = userData?['email'] ?? 'No email';
                          
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                customerName,
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  fontWeight: FontWeight.w500,
                                  color: Color(0xFF444750),
                                ),
                              ),
                              Text(
                                customerEmail,
                                style: TextStyle(
                                  fontSize: 12.sp,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
                
                SizedBox(height: 12.h),
                
                                 // Location details
                 Row(
                   children: [
                     Icon(Icons.location_on, color: Colors.grey[600], size: 18.w),
                     SizedBox(width: 8.w),
                     Expanded(
                       child: FutureBuilder<QuerySnapshot>(
                         future: FirebaseFirestore.instance
                             .collection('locations')
                             .where('building_id', isEqualTo: booking['locationId'])
                             .limit(1)
                             .get(),
                         builder: (context, snapshot) {
                           if (snapshot.connectionState == ConnectionState.waiting) {
                             return Text('Loading location...', style: TextStyle(fontSize: 14.sp));
                           }
                           
                           if (snapshot.hasError) {
                             return Text(
                               'Error loading location',
                               style: TextStyle(fontSize: 14.sp, color: Colors.red),
                             );
                           }
                           
                           final docs = snapshot.data?.docs ?? [];
                           if (docs.isEmpty) {
                             return Text(
                               'Building: ${booking['locationId'] ?? 'Unknown'}',
                               style: TextStyle(fontSize: 14.sp, color: Colors.grey[600]),
                             );
                           }
                           
                           final locationDoc = docs.first;
                           final locationData = locationDoc.data() as Map<String, dynamic>?;
                           final locationName = locationData?['name'] ?? 'Unknown Location';
                           final address = locationData?['address'] ?? '';
                           
                           return Column(
                             crossAxisAlignment: CrossAxisAlignment.start,
                             children: [
                               Text(
                                 locationName,
                                 style: TextStyle(
                                   fontSize: 14.sp,
                                   fontWeight: FontWeight.w500,
                                   color: Color(0xFF444750),
                                 ),
                               ),
                               if (address.isNotEmpty)
                                 Text(
                                   address,
                                   style: TextStyle(
                                     fontSize: 12.sp,
                                     color: Colors.grey[600],
                                   ),
                                 ),
                             ],
                           );
                         },
                       ),
                     ),
                   ],
                 ),
                
                SizedBox(height: 16.h),
                
                // Action buttons
                if (status == 'scheduled' || status == 'assigned')
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () => _updateJobStatus(bookingId, 'in_progress'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Color(0xFF23A6B7),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8.r),
                            ),
                          ),
                          child: Text(
                            'Start Job',
                            style: TextStyle(color: Colors.white, fontSize: 14.sp),
                          ),
                        ),
                      ),
                    ],
                  )
                else if (status == 'in_progress')
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () => _updateJobStatus(bookingId, 'completed'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Color(0xFF4CAF50),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8.r),
                            ),
                          ),
                          child: Text(
                            'Mark Complete',
                            style: TextStyle(color: Colors.white, fontSize: 14.sp),
                          ),
                        ),
                      ),
                    ],
                  )
                else if (status == 'completed')
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                    decoration: BoxDecoration(
                      color: Color(0xFF4CAF50).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20.r),
                      border: Border.all(color: Color(0xFF4CAF50).withOpacity(0.3)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.check_circle, color: Color(0xFF4CAF50), size: 16.w),
                        SizedBox(width: 8.w),
                        Text(
                          'Job Completed',
                          style: TextStyle(
                            color: Color(0xFF4CAF50),
                            fontWeight: FontWeight.bold,
                            fontSize: 12.sp,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }



  Color _getStatusColor(String status) {
    switch (status) {
      case 'scheduled':
        return Color(0xFF2196F3); // Light Blue
      case 'assigned':
        return Color(0xFF23A6B7); // Blue
      case 'in_progress':
        return Color(0xFFFF9800); // Orange
      case 'completed':
        return Color(0xFF4CAF50); // Green
      default:
        return Colors.grey;
    }
  }

  String _getStatusText(String status) {
    switch (status) {
      case 'scheduled':
        return 'Scheduled';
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

  Future<void> _updateJobStatus(String bookingId, String newStatus) async {
    try {
      await FirebaseFirestore.instance
          .collection('bookings')
          .doc(bookingId)
          .update({
        'status': newStatus,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Job status updated to: ${_getStatusText(newStatus)}'),
          backgroundColor: _getStatusColor(newStatus),
        ),
      );
    } catch (e) {
      print('Error updating job status: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error updating job status: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  /// Navigate to different screens based on bottom navigation selection
  void _navigateToScreen(int index) {
    switch (index) {
      case 0:
        // Dashboard
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => CleanerDashboardView(selectedIndex: 0)),
        );
        break;
      case 1:
        // Jobs - already on this screen
        break;
      case 2:
        // Messages
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => CleanerDashboardView(selectedIndex: 2)),
        );
        break;
      case 3:
        // Inventory
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => CleanerDashboardView(selectedIndex: 3)),
        );
        break;
      case 4:
        // Profile
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => CleanerDashboardView(selectedIndex: 4)),
        );
        break;
    }
  }
}
