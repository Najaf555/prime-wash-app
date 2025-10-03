import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../widget/bottom_nav_bar.dart';
import 'home_view.dart';
import 'message_view.dart';
import 'notification_view.dart';
import 'user_profile.dart';
import 'dashboard_view.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class EditProfileView extends StatefulWidget {
  final bool isAdmin;
  const EditProfileView({super.key, this.isAdmin = false});

  @override
  State<EditProfileView> createState() => _EditProfileViewState();
}

class _EditProfileViewState extends State<EditProfileView> {
  final TextEditingController _firstNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  bool _isLoading = true;
  String _displayName = 'Loading...';

  @override
  void initState() {
    super.initState();
    _loadUserData();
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
            _firstNameController.text = userData['fullName'] ?? user.displayName ?? 'User';
            _emailController.text = userData['email'] ?? user.email ?? '';
            _phoneController.text = userData['phone_number'] ?? '+100******90';
            _displayName = userData['fullName'] ?? user.displayName ?? 'User';
            _isLoading = false;
          });
        } else {
          // Fallback to Firebase Auth data
          setState(() {
            _firstNameController.text = user.displayName ?? 'User';
            _emailController.text = user.email ?? '';
            _phoneController.text = '+100******90';
            _displayName = user.displayName ?? 'User';
            _isLoading = false;
          });
        }
      } else {
        setState(() {
          _firstNameController.text = 'Not logged in';
          _emailController.text = 'No email';
          _phoneController.text = '+100******90';
          _displayName = 'Not logged in';
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading user data: $e');
      setState(() {
        _firstNameController.text = 'Error loading data';
        _emailController.text = 'Error loading email';
        _phoneController.text = '+100******90';
        _displayName = 'Error loading data';
        _isLoading = false;
      });
    }
  }

  Future<void> _saveChanges() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        // Update user data in Firestore
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .update({
          'fullName': _firstNameController.text.trim(),
          'email': _emailController.text.trim(),
          'phone_number': _phoneController.text.trim(),
        });

        // Show success message
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Profile updated successfully!'),
            backgroundColor: Color(0xFF23A6B7),
            duration: Duration(seconds: 2),
          ),
        );

        // Navigate back to profile screen
        Navigator.pop(context);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('User not logged in'),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      print('Error saving user data: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to update profile. Please try again.'),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 2),
        ),
      );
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
      body: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 18.h),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(height: 8.h),
              Stack(
                alignment: Alignment.bottomRight,
                children: [
                  CircleAvatar(
                    radius: 44.r,
                    backgroundImage: AssetImage('assets/images/User.png'),
                  ),
                  Positioned(
                    bottom: 4.h,
                    right: 4.w,
                    child: Container(
                      width: 28.w,
                      height: 28.h,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(color: Color(0xFFE86B2A), width: 1.5.w),
                      ),
                      child: Icon(Icons.edit, color: Color(0xFFE86B2A), size: 18.sp),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 8.h),
              Text(
                _isLoading ? 'Loading...' : _displayName, 
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18.sp)
              ),
              SizedBox(height: 18.h),
              _buildTextField(_firstNameController, 'First Name'),
              SizedBox(height: 14.h),
              _buildTextField(_emailController, 'Email'),
              SizedBox(height: 14.h),
              _buildTextField(_phoneController, 'Phone Number'),
              SizedBox(height: 28.h),
              SizedBox(
                width: double.infinity,
                height: 48.h,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _saveChanges,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Color(0xFF23A6B7),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(28.r),
                    ),
                    elevation: 0,
                  ),
                  child: _isLoading 
                    ? SizedBox(
                        width: 20.w,
                        height: 20.h,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : Text('Save Changes', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16.sp)),
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: Container(
        margin: EdgeInsets.only(left: 19.w, right: 19.w, bottom: 8.h),
        child: BottomNavBar(
          selectedIndex: 3, // Always show profile as selected
          onItemTapped: (index) {
            if (index == 0) {
              if (widget.isAdmin) {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (context) => DashboardView(selectedIndex: 0, isAdmin: true)),
                );
              } else {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (context) => const HomeView(isAdmin: false)),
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
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (context) => UserProfileView(isAdmin: widget.isAdmin)),
              );
            }
          },
        ),
      ),
    );
  }

  Widget _buildTextField(TextEditingController controller, String hint) {
    return TextField(
      controller: controller,
      decoration: InputDecoration(
        hintText: hint,
        contentPadding: EdgeInsets.symmetric(horizontal: 18.w, vertical: 12.h),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(28.r),
          borderSide: const BorderSide(color: Colors.black12),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(28.r),
          borderSide: const BorderSide(color: Colors.black12),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(28.r),
          borderSide: const BorderSide(color: Color(0xFF23A6B7)),
        ),
        filled: true,
        fillColor: Colors.white,
      ),
    );
  }
}
