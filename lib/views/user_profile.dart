import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../widget/bottom_nav_bar.dart';
import 'home_view.dart';
import 'message_view.dart';
import 'notification_view.dart';
import 'location_view.dart';
import 'language_view.dart';
import 'edit_profile.dart';
import 'order_view.dart';
import 'dashboard_view.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'login_view.dart';
import '../utils/credential_manager.dart';

class UserProfileView extends StatefulWidget {
  final bool isAdmin;
  final bool isCleaner;
  const UserProfileView({super.key, this.isAdmin = false, this.isCleaner = false});

  @override
  State<UserProfileView> createState() => _UserProfileViewState();
}

class _UserProfileViewState extends State<UserProfileView> with WidgetsBindingObserver {
  String _userName = 'Loading...';
  String _userEmail = 'Loading...';
  bool _isLoading = true;
  bool _isLoggingOut = false; // Add logout loading state
  String _userType = 'user'; // Track user type (user, Cleaner, admin)

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadUserData();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Refresh data when app comes back to foreground
      _loadUserData();
    }
  }

  Future<void> _loadUserData() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        // Get user data from Firestore
        final userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();
        
        if (userDoc.exists) {
          final userData = userDoc.data() as Map<String, dynamic>;
          setState(() {
            _userName = userData['fullName'] ?? user.displayName ?? 'User';
            _userEmail = userData['email'] ?? user.email ?? 'No email';
            _userType = userData['userType'] ?? 'user';
            _isLoading = false;
          });
          print('👤 User Profile Data Loaded:');
          print('   - Name: ${userData['fullName'] ?? user.displayName ?? 'User'}');
          print('   - Email: ${userData['email'] ?? user.email ?? 'No email'}');
          print('   - User Type: ${userData['userType'] ?? 'user'}');
          print('   - Back Button: ${userData['userType'] == 'Cleaner' ? 'Hidden' : 'Visible'}');
        } else {
          // Fallback to Firebase Auth data
          setState(() {
            _userName = user.displayName ?? 'User';
            _userEmail = user.email ?? 'No email';
            _userType = 'user';
            _isLoading = false;
          });
        }
      } else {
        setState(() {
          _userName = 'Not logged in';
          _userEmail = 'No email';
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading user data: $e');
      setState(() {
        _userName = 'Error loading data';
        _userEmail = 'Error loading email';
        _isLoading = false;
      });
    }
  }

  void _showLogoutDialog(BuildContext context) {
    print('🔄 Showing logout dialog...'); // Debug print
    showDialog(
      context: context,
      barrierDismissible: false, // Prevent accidental dismissal
      builder: (BuildContext dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.r)),
        title: Text('Log out', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20.sp)),
        content: Text('Do you want to log out?', style: TextStyle(fontSize: 16.sp)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            style: TextButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: const Color(0xFFE86B2A),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
              child: Text('Cancel', style: TextStyle(fontSize: 16.sp)),
            ),
          ),
          TextButton(
            onPressed: _isLoggingOut ? null : () async {
              print('🔄 Logout button tapped!'); // Debug print
              
              // Set loading state
              setState(() {
                _isLoggingOut = true;
              });
              print('✅ Loading state set to true'); // Debug print
              
              // Close the dialog first
              Navigator.of(context).pop();
              print('✅ Dialog closed'); // Debug print
              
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
                print('✅ Loading snackbar shown'); // Debug print
              }
              
              try {
                print('🔄 Starting logout process...'); // Debug print
                
                // Clear user session data but preserve Remember Me credentials
                await CredentialManager.clearUserSession();
                print('✅ User session cleared');
              
              // Sign out from Firebase
              await FirebaseAuth.instance.signOut();
                print('✅ Firebase sign out completed');
              
                // Navigate to login screen
                if (mounted) {
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (context) => const LoginView()),
                (route) => false,
              );
                  print('✅ Navigation to login completed');
                }
              } catch (e) {
                print('❌ Error during logout: $e');
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Error logging out: $e'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
                // Reset loading state on error
                if (mounted) {
                  setState(() {
                    _isLoggingOut = false;
                  });
                }
              }
            },
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFFE86B2A),
              backgroundColor: Colors.white,
              side: const BorderSide(color: Color(0xFFE86B2A)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
              child: _isLoggingOut
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFE86B2A)),
                          ),
                        ),
                        SizedBox(width: 8),
                        Text('Logging out...', style: TextStyle(fontSize: 16.sp)),
                      ],
                    )
                  : Text('Log out', style: TextStyle(fontSize: 16.sp)),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    print('🔍 Building UserProfileView:');
    print('   - User Type: $_userType');
    print('   - Is Cleaner (widget): ${widget.isCleaner}');
    print('   - Back Button: ${(widget.isCleaner || _userType == 'Cleaner') ? 'Hidden' : 'Visible'}');
    print('   - Is Loading: $_isLoading');
    
    return Scaffold(
      appBar: (widget.isCleaner || _userType == 'Cleaner') ? null : AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false, // Never show default back button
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
        title: Text('Profile', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 22.sp)),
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
          // Custom header for cleaners (no AppBar)
          if (widget.isCleaner || _userType == 'Cleaner')
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                color: Colors.white,
                padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 12.h, left: 18.w, right: 18.w, bottom: 12.h),
                child: Column(
                  children: [
                    Text(
                      'Profile',
                      style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 22.sp),
                      textAlign: TextAlign.center,
                    ),
                    SizedBox(height: 1.h),
                    Container(
                      width: double.infinity,
                      height: 1.h,
                      color: Colors.black12,
                    ),
                  ],
                ),
              ),
            ),
          Padding(
            padding: EdgeInsets.only(
              left: 18.w, 
              right: 18.w, 
              top: (widget.isCleaner || _userType == 'Cleaner') ? 80.h : 12.h, // Add top padding for cleaner header
              bottom: 12.h
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Profile info and edit
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Image.asset(
                      'assets/images/User.png',
                      width: 80.w,
                      height: 80.w,
                      fit: BoxFit.contain,
                    ),
                    SizedBox(width: 12.w),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isLoading ? 'Loading...' : _userName, 
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18.sp)
                        ),
                        SizedBox(height: 2.h),
                        Text(
                          _isLoading ? 'Loading...' : _userEmail, 
                          style: TextStyle(color: Colors.black54, fontSize: 11.sp)
                        ),
                      ],
                    ),
                    Spacer(),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.edit, color: Colors.grey, size: 15.sp),
                        SizedBox(width: 4.w),
                        GestureDetector(
                          onTap: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(builder: (context) => EditProfileView(isAdmin: widget.isAdmin)),
                            );
                            // Refresh data when returning from edit screen
                            _loadUserData();
                          },
                          child: Text('Edit profile', style: TextStyle(color: Colors.black54, fontSize: 11.sp)),
                        ),
                      ],
                    ),
                  ],
                ),
                SizedBox(height: 18.h),
                // Options
                GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => OrdersView(isAdmin: widget.isAdmin)),
                    );
                  },
                  child: _ProfileOption(icon: Icons.receipt_long, label: 'My orders'),
                ),
                GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => LocationView(isAdmin: widget.isAdmin)),
                    );
                  },
                  child: _ProfileOption(icon: Icons.location_on_outlined, label: 'Location'),
                ),
                GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => LanguageView(isAdmin: widget.isAdmin)),
                    );
                  },
                  child: _ProfileOption(icon: Icons.language, label: 'Languages'),
                ),
                GestureDetector(
                  onTap: () => _showLogoutDialog(context),
                  child: _ProfileOption(icon: Icons.logout, label: 'Log out'),
                ),
              ],
            ),
          ),
          Positioned(
            left: 19.w,
            right: 19.w,
            bottom: 8.h,
            child: BottomNavBar(
              selectedIndex: 3, // Always show profile as selected
              onItemTapped: (index) {
                if (index == 0) {
                  if (widget.isAdmin) {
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
                    MaterialPageRoute(builder: (context) => MessageView(isAdmin: widget.isAdmin)),
                  );
                } else if (index == 2) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => NotificationView(isAdmin: widget.isAdmin)),
                  );
                } else if (index == 3) {
                  // Already on profile
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileOption extends StatelessWidget {
  final IconData icon;
  final String label;
  const _ProfileOption({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 6.h),
      child: Row(
        children: [
          Container(
            width: 44.w,
            height: 44.w,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Color(0xFFE86B2A), width: 1.5.w),
              color: Colors.white,
            ),
            child: Icon(icon, color: Color(0xFFE86B2A), size: 24.sp),
          ),
          SizedBox(width: 16.w),
          Expanded(
            child: Text(label, style: TextStyle(fontSize: 16.sp)),
          ),
          Icon(Icons.chevron_right, color: Color(0xFFE86B2A)),
        ],
      ),
    );
  }
}
