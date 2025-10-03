import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'add_users.dart';
import 'login_view.dart';
import 'add_location_view.dart'; // Added import for AddLocationView
import 'add_package_view.dart';
import 'manage_packages_view.dart';
import 'user_management_view.dart'; // Added import for UserManagementView
import 'message_view.dart';
import 'conversation_view.dart';
import 'subscription_user_view.dart';
import 'task_management_view.dart';
import 'vehicle_types_view.dart';
import 'time_slot_management_view.dart'; // Added import for TimeSlotManagementView
import '../utils/credential_manager.dart';

class AdminDashboardView extends StatefulWidget {
  final int selectedIndex;
  const AdminDashboardView({super.key, this.selectedIndex = 0});

  @override
  State<AdminDashboardView> createState() => _AdminDashboardViewState();
}

class _AdminDashboardViewState extends State<AdminDashboardView> with TickerProviderStateMixin {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  bool _sidebarOpen = false;
  late int _selectedIndex;
  AnimationController? _animationController;
  Animation<double>? _slideAnimation;
  
  // User count animation variables
  AnimationController? _userCountController;
  Animation<int>? _userCountAnimation;
  int _actualUserCount = 0;
  int _displayedUserCount = 0;
  bool _isLoadingUserCount = true;
  DateTime? _lastUpdated;
  bool _isLoggingOut = false; // Add logout loading state

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.selectedIndex;
    _animationController = AnimationController(
      duration: Duration(milliseconds: 300),
      vsync: this,
    );
    _slideAnimation = Tween<double>(
      begin: -240.w,
      end: 0,
    ).animate(CurvedAnimation(
      parent: _animationController!,
      curve: Curves.easeInOut,
    ));
    
    // Initialize user count animation controller
    _userCountController = AnimationController(
      duration: Duration(milliseconds: 2000),
      vsync: this,
    );
    
    // Fetch user count and start animation
    _fetchUserCount();
  }

  @override
  void dispose() {
    _animationController?.dispose();
    _userCountController?.dispose();
    super.dispose();
  }

  void _setSidebarOpen(bool open) {
    setState(() {
      _sidebarOpen = open;
    });
    if (_animationController != null) {
      if (open) {
        _animationController!.forward();
      } else {
        _animationController!.reverse();
      }
    }
  }

  // Fetch actual user count from Firestore
  Future<void> _fetchUserCount() async {
    try {
      final QuerySnapshot userSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .get();
      
        setState(() {
          _actualUserCount = userSnapshot.docs.length;
          _isLoadingUserCount = false;
        _lastUpdated = DateTime.now();
        });
        
        // Start the animated counter
        _startUserCountAnimation();
    } catch (e) {
      print('Error fetching user count: $e');
        setState(() {
        _isLoadingUserCount = false;
          _actualUserCount = 0;
      });
    }
  }

  // Start the animated counter from 0 to actual user count
  void _startUserCountAnimation() {
    if (_userCountController != null) {
    _userCountAnimation = IntTween(
      begin: 0,
      end: _actualUserCount,
    ).animate(CurvedAnimation(
      parent: _userCountController!,
        curve: Curves.easeOutCubic,
    ));

    _userCountAnimation!.addListener(() {
        setState(() {
          _displayedUserCount = _userCountAnimation!.value;
        });
      });
      
      _userCountController!.forward();
    }
  }
  
  // Refresh user count and restart animation
  void _refreshUserCount() {
    setState(() {
      _isLoadingUserCount = true;
      _displayedUserCount = 0;
    });
    
    if (_userCountController != null) {
      _userCountController!.reset();
    }
    
    _fetchUserCount();
    
    // Show refresh feedback
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
        content: Text('Refreshing user count...'),
        duration: Duration(seconds: 1),
        backgroundColor: Color(0xFF23A6B7),
      ),
    );
  }
  
  // Format number with commas for better readability
  String _formatNumber(int number) {
    if (number < 1000) return number.toString();
    if (number < 1000000) {
      double value = number / 1000.0;
      return '${value.toStringAsFixed(value.truncateToDouble() == value ? 0 : 1)}K';
    }
    double value = number / 1000000.0;
    return '${value.toStringAsFixed(value.truncateToDouble() == value ? 0 : 1)}M';
  }

  void _logout() async {
    if (_isLoggingOut) return; // Prevent multiple taps
    
    print('Logout button tapped!'); // Debug print
    
    // Set loading state
    setState(() {
      _isLoggingOut = true;
    });
    
    // Show loading indicator
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              ),
              SizedBox(width: 12),
              Text('Logging out...'),
            ],
          ),
          backgroundColor: Color(0xFFE86B2A),
          duration: Duration(seconds: 2),
        ),
      );
    }
    
    try {
      print('Attempting to sign out from Firebase...'); // Debug print
      
      // Clear user session data but preserve Remember Me credentials
      await CredentialManager.clearUserSession();
      print('✅ User session cleared');
      
      await FirebaseAuth.instance.signOut();
      print('✅ Successfully signed out from Firebase'); // Debug print
      
      if (!mounted) return; // Check if widget is still mounted
      
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => LoginView()),
        (route) => false,
      );
      print('✅ Navigation to LoginView completed'); // Debug print
    } catch (e) {
      print('❌ Error during logout: $e'); // Debug print
      if (!mounted) return;
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error logging out: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
      
      // Reset loading state on error
      if (mounted) {
        setState(() {
          _isLoggingOut = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: Colors.white,
      appBar: AppBar(
          backgroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Row(
                    children: [
                        IconButton(
                          icon: Icon(Icons.menu, color: Colors.black, size: 28.w),
              onPressed: () {
                _scaffoldKey.currentState?.openDrawer();
              },
                        ),
                      SizedBox(width: 12.w),
                      CircleAvatar(
                        radius: 22.r,
                        backgroundImage: AssetImage('assets/images/user1.png'),
                      ),
                      SizedBox(width: 12.w),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Welcome,', style: TextStyle(fontSize: 13.sp, color: Colors.black54)),
                Text('Admin', style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold, color: Colors.black)),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.refresh, color: Colors.black, size: 24.w),
            onPressed: _refreshUserCount,
            tooltip: 'Refresh user count',
          ),
          SizedBox(width: 8.w),
        ],
      ),
      drawer: Drawer(
        child: Container(
          color: Color(0xFF23A6B7),
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              DrawerHeader(
                decoration: BoxDecoration(color: Color(0xFF23A6B7)),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundImage: AssetImage('assets/images/user1.png'),
                    ),
                    SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('Helen', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
                        Text('CLEANER', style: TextStyle(color: Colors.white70, fontSize: 13)),
                      ],
                    ),
                  ],
                ),
              ),
              ListTile(
                leading: Icon(Icons.dashboard, color: Color(0xFFE86B2A)),
                title: Text('Dashboard', style: TextStyle(color: Colors.white)),
                onTap: () => Navigator.pop(context),
              ),
              ListTile(
                leading: Icon(Icons.mail_outline, color: Color(0xFFE86B2A)),
                title: Text('Task Management', style: TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => TaskManagementView()),
                  );
                },
              ),
              ListTile(
                leading: Icon(Icons.bar_chart, color: Color(0xFFE86B2A)),
                title: Text('Reviews', style: TextStyle(color: Colors.white)),
                onTap: () {},
              ),
              ListTile(
                leading: Icon(Icons.settings, color: Color(0xFFE86B2A)),
                title: Text('Inventory', style: TextStyle(color: Colors.white)),
                onTap: () {},
              ),
              ListTile(
                leading: Icon(Icons.logout, color: Colors.red[400]),
                title: Text('Logout', style: TextStyle(color: Colors.white)),
                onTap: () async {
                  // Clear SharedPreferences
                  SharedPreferences prefs = await SharedPreferences.getInstance();
                  await prefs.remove('userType');
                  await prefs.remove('userId');
                  await prefs.remove('otp_verified');
                  
                  Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(builder: (context) => LoginView()),
                    (route) => false,
                  );
                },
              ),
            ],
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
                // Main content
                Expanded(
                  child: SingleChildScrollView(
                padding: EdgeInsets.only(bottom: 100.h),
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 8.h),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text('Dashboard', style: TextStyle(fontSize: 24.sp, fontWeight: FontWeight.bold, color: Color(0xFFF16726))),
                      SizedBox(height: 4.h),
                          // Dashboard Cards and Add User Button
                          Column(
                            children: [
                              // First row - Users and Reviews
                              Row(
                                children: [
                                  Expanded(
                                    child: _dashboardCard(
                                      'Users', 
                                      _isLoadingUserCount 
                                        ? '...' 
                                        : _formatNumber(_displayedUserCount), 
                                      _isLoadingUserCount 
                                        ? 'Loading...' 
                                        : '↑${_formatNumber((_actualUserCount * 0.12).round())} More vs last month', 
                                      Color(0xFFE86B2A)
                                    ),
                                  ),
                                  SizedBox(width: 16.w),
                                  Expanded(
                                    child: _dashboardCard('Reviews', '89', '↑12 New vs last week', Color(0xFF23A6B7)), // Blue
                                  ),
                                ],
                              ),
                              SizedBox(height: 12.h),
                              // Second row - Revenue and Tasks
                              Row(
                                children: [
                                  Expanded(
                                child: _dashboardCard('Revenue', '24,500', '↑2,300 vs last month', Color(0xFFE86B2A)), // Orange
                                  ),
                                  SizedBox(width: 16.w),
                                  Expanded(
                                child: _dashboardCard('Tasks', '45', '↑8 Pending tasks', Color(0xFF23A6B7)), // Blue
                              ),
                            ],
                          ),
                          SizedBox(height: 16.h),
                          // Packages management row
                          Row(
                            children: [
                              Expanded(
                                child: GestureDetector(
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(builder: (context) => AddPackageView()),
                                    );
                                  },
                                  child: Container(
                                    padding: EdgeInsets.all(8.w),
                                    decoration: BoxDecoration(
                                      color: Color(0xFF23A6B7),
                                      borderRadius: BorderRadius.circular(20.r),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withOpacity(0.1),
                                          blurRadius: 8,
                                          offset: Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      crossAxisAlignment: CrossAxisAlignment.center,
                                      children: [
                                        Icon(Icons.add_box, color: Colors.white, size: 32.w),
                                        SizedBox(height: 8.h),
                                        Text('Add Packages', style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold, color: Colors.white)),
                                        SizedBox(height: 4.h),
                                        Text('Tap to add packages', style: TextStyle(fontSize: 11.sp, color: Colors.white.withOpacity(0.9))),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(width: 16.w),
                              Expanded(
                                child: GestureDetector(
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(builder: (context) => ManagePackagesView()),
                                    );
                                  },
                                  child: Container(
                                    padding: EdgeInsets.all(8.w),
                                    decoration: BoxDecoration(
                                      color: Color(0xFFE86B2A),
                                      borderRadius: BorderRadius.circular(20.r),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withOpacity(0.1),
                                          blurRadius: 8,
                                          offset: Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      crossAxisAlignment: CrossAxisAlignment.center,
                                      children: [
                                        Icon(Icons.edit, color: Colors.white, size: 32.w),
                                        SizedBox(height: 8.h),
                                        Text('Manage Packages', style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold, color: Colors.white)),
                                        SizedBox(height: 4.h),
                                        Text('Edit or delete packages', style: TextStyle(fontSize: 11.sp, color: Colors.white.withOpacity(0.9))),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
                          SizedBox(height: 16.h),
                          // Third row - Add User on left, empty on right
                          Row(
                            children: [
                              Expanded(
                                child: _dashboardCard('Add User', '👤', 'Tap to add new user', Color(0xFFF16726)),
                              ),
                              SizedBox(width: 16.w),
                              Expanded(
                                child: _dashboardCard('User Management', '👥', 'Manage existing users', Color(0xFF23A6B7)),
                              ),
                            ],
                          ),
                          SizedBox(height: 16.h),
                          Row(
                            children: [
                              Expanded(
                                child: GestureDetector(
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(builder: (context) => ConversationView(isAdmin: true)),
                                    );
                                  },
                                  child: Container(
                                    padding: EdgeInsets.all(8.w),
                                    decoration: BoxDecoration(
                                      color: Color(0xFFE86B2A), // Solid orange color
                                      borderRadius: BorderRadius.circular(20.r),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withOpacity(0.1),
                                          blurRadius: 8,
                                          offset: Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      crossAxisAlignment: CrossAxisAlignment.center,
                                      children: [
                                        Icon(Icons.chat, color: Colors.white, size: 32.w), // Solid white
                                        SizedBox(height: 8.h),
                                        Text('User Conversation', style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold, color: Colors.white)), // Solid white
                                        SizedBox(height: 4.h),
                                        Text('Tap to view conversations', style: TextStyle(fontSize: 11.sp, color: Colors.white.withOpacity(0.9))), // Updated text
                                      ],
                                    ),
            ),
          ),
        ),
                              SizedBox(width: 16.w),
                              Expanded(
                                child: GestureDetector(
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(builder: (context) => SubscriptionUserView()),
                                    );
                                  },
                                  child: Container(
                                    padding: EdgeInsets.all(8.w),
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [
                                          Color(0xFFF16726), // Orange
                                          Color(0xFFE86B2A), // Darker orange
                                        ],
                                      ),
                                      borderRadius: BorderRadius.circular(20.r),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Color(0xFFF16726).withOpacity(0.3),
                                          blurRadius: 8,
                                          offset: Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      crossAxisAlignment: CrossAxisAlignment.center,
                                      children: [
                                        Icon(Icons.subscriptions, color: Colors.white, size: 32.w),
                                        SizedBox(height: 8.h),
                                        Text('User Subscriptions', style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold, color: Colors.white)),
                                        SizedBox(height: 4.h),
                                        Text('Manage subscriptions', style: TextStyle(fontSize: 11.sp, color: Colors.white.withOpacity(0.9))),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 16.h),
                          Row(
                            children: [
                              Expanded(
            child: GestureDetector(
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(builder: (context) => AddLocationView()),
                                    );
                                  },
              child: Container(
                                    padding: EdgeInsets.all(8.w),
                                    decoration: BoxDecoration(
                                      color: Color(0xFF23A6B7),
                                      borderRadius: BorderRadius.circular(20.r),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withOpacity(0.1),
                                          blurRadius: 8,
                                          offset: Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      crossAxisAlignment: CrossAxisAlignment.center,
                                      children: [
                                        Icon(Icons.location_on, color: Colors.white, size: 32.w),
                                        SizedBox(height: 8.h),
                                        Text('Manage locations', style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold, color: Colors.white)),
                                        SizedBox(height: 4.h),
                                        Text('Edit delete or add location', style: TextStyle(fontSize: 11.sp, color: Colors.white.withOpacity(0.9))),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(width: 16.w),
                              Expanded(
                                child: GestureDetector(
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(builder: (context) => TaskManagementView()),
                                    );
                                  },
                                  child: Container(
                                    padding: EdgeInsets.all(8.w),
                                    decoration: BoxDecoration(
                                      color: Color(0xFFF16726),
                                      borderRadius: BorderRadius.circular(20.r),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withOpacity(0.1),
                                          blurRadius: 8,
                                          offset: Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      crossAxisAlignment: CrossAxisAlignment.center,
                                      children: [
                                        Icon(Icons.task_alt, color: Colors.white, size: 32.w),
                                        SizedBox(height: 8.h),
                                        Text('Task Management', style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold, color: Colors.white)),
                                        SizedBox(height: 4.h),
                                        Text('Add and manage tasks', style: TextStyle(fontSize: 11.sp, color: Colors.white.withOpacity(0.9))),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 16.h),
                          // Vehicle Types Management row
                          Row(
                            children: [
                              Expanded(
                                child: GestureDetector(
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(builder: (context) => VehicleTypesView()),
                                    );
                                  },
                                  child: Container(
                                    padding: EdgeInsets.all(8.w),
                                    decoration: BoxDecoration(
                                      color: Color(0xFFE86B2A), // Orange color for vehicle types
                                      borderRadius: BorderRadius.circular(20.r),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withOpacity(0.1),
                                          blurRadius: 8,
                                          offset: Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      crossAxisAlignment: CrossAxisAlignment.center,
                                      children: [
                                        Icon(Icons.directions_car, color: Colors.white, size: 32.w),
                                        SizedBox(height: 8.h),
                                        Text('Vehicle Types', style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold, color: Colors.white)),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(width: 16.w),
                              Expanded(
                                child: GestureDetector(
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(builder: (context) => TimeSlotManagementView()),
                                    );
                                  },
                                  child: Container(
                                    padding: EdgeInsets.all(8.w),
                                    decoration: BoxDecoration(
                                      color: Color(0xFF23A6B7), // Blue color for time slot management
                                      borderRadius: BorderRadius.circular(20.r),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withOpacity(0.1),
                                          blurRadius: 8,
                                          offset: Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      crossAxisAlignment: CrossAxisAlignment.center,
                                      children: [
                                        Icon(Icons.schedule, color: Colors.white, size: 32.w),
                                        SizedBox(height: 8.h),
                                        Text('Time Slot Management', style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold, color: Colors.white)),
                                        SizedBox(height: 4.h),
                                        Text('Manage time slots', style: TextStyle(fontSize: 11.sp, color: Colors.white.withOpacity(0.9))),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),

                        ],
                      ),
                    ],
              ),
            ),
          ),
            ),
          ],
        ),
      ),
      // Remove all sidebar/slidebar logic and widgets
    );
  }

  Widget _dashboardCard(String title, String value, String trend, Color color) {
    return Container(
      padding: EdgeInsets.all(8.w), // Reduced padding
      decoration: BoxDecoration(
        color: color, // Use solid color background
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: Offset(0, 2),
            ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(20.r),
            onTap: title == 'Add User' ? () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => AddUsersView()),
              );
            } : title == 'User Management' ? () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => UserManagementView()),
              );
            } : null,
            child: Padding(
              padding: EdgeInsets.all(8.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(fontSize: 11.sp, color: Colors.white, fontWeight: FontWeight.w500)), // Reduced font size
                  SizedBox(height: 3.h), // Reduced spacing
                // Special handling for Users card to show loading state
                title == 'Users' && _isLoadingUserCount
                    ? Row(
                        children: [
                          SizedBox(
                            width: 16.w,
                            height: 16.w,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          ),
                          SizedBox(width: 8.w),
                          Text('Loading...', style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold, color: Colors.white)),
                        ],
                      )
                    : Text(value, style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold, color: Colors.white)), // Reduced font size
                  SizedBox(height: 1.h), // Reduced spacing
                  Text(trend, style: TextStyle(fontSize: 9.sp, color: Colors.white.withOpacity(0.9))), // Reduced font size
                ],
            ),
          ),
        ),
      ),
    );
  }
} 