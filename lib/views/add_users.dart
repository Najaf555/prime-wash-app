import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'admin_dashboard_view.dart';

class AddUsersView extends StatefulWidget {
  final bool isAdmin;
  const AddUsersView({super.key, this.isAdmin = true});

  @override
  State<AddUsersView> createState() => _AddUsersViewState();
}

class _AddUsersViewState extends State<AddUsersView> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  bool _isLoading = false;
  String? _selectedGender;
  String? _selectedStatus;

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  void _submitForm() async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isLoading = true;
      });
      
      try {
        // Check if admin is authenticated
        User? currentUser = FirebaseAuth.instance.currentUser;
        if (currentUser == null) {
          throw Exception('Admin not authenticated');
        }
        
        // Store admin's current auth state
        String adminEmail = currentUser.email ?? '';
        String adminUid = currentUser.uid;
        
        // Get stored admin password from SharedPreferences
        SharedPreferences prefs = await SharedPreferences.getInstance();
        String? storedAdminPassword = prefs.getString('admin_password');
        
        if (storedAdminPassword == null) {
          // If admin password is not stored, show error
          setState(() {
            _isLoading = false;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Admin credentials not found. Please log in again.'),
              backgroundColor: Colors.red,
            ),
          );
          return;
        }
        
        // Create Firebase Auth user first
        UserCredential userCredential = await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: _emailController.text.trim(),
          password: 'defaultPassword123', // Default password that user will change
        );
        
        // Store the new user's UID
        String newUserId = userCredential.user!.uid;
        
        // Create user data map - Admin can only create Cleaner users
        Map<String, dynamic> userData = {
          'uid': newUserId,
          'fullName': _fullNameController.text.trim(),
          'email': _emailController.text.trim(),
          'phone_number': _phoneController.text.trim(),
          'address': _addressController.text.trim(),
          'userType': 'Cleaner', // Fixed to Cleaner for admin-created users
          'gender': _selectedGender ?? 'Not Specified',
          'status': _selectedStatus ?? 'Active',
           'isActive': true, // Required for location assignment system
           'max_cars_per_day': 5, // Default capacity for cleaner
           'assigned_dates': {}, // Empty map to track daily assignments
          'otp_verified': false,
          'createdAt': FieldValue.serverTimestamp(),
          'createdBy': adminEmail,
          'needsPasswordChange': true, // Flag to prompt user to change password
        };
        
                 print('🏗️ === CREATING CLEANER USER ===');
         print('📋 User Data: ${userData.toString()}');
         print('👷 User Type: Cleaner');
         print('✅ isActive: true');
         print('🚗 Max Cars Per Day: 5');
         print('📅 Assigned Dates: {} (empty map)');
        
        // Save to Firestore
        await FirebaseFirestore.instance
            .collection('users')
            .doc(newUserId)
            .set(userData);
        
                 print('✅ Cleaner user saved to Firestore successfully!');
         print('📁 Collection: users');
         print('🆔 Document ID: $newUserId');
         print('👷 User Type: Cleaner');
         print('✅ isActive: true');
         print('🚗 Max Cars Per Day: 5');
         print('📅 Assigned Dates: {} (ready for location assignments)');
        
        // IMPORTANT: Sign back in as admin to restore admin session
        await FirebaseAuth.instance.signOut();
        
        // Try to sign back in as admin using stored credentials
        try {
          await FirebaseAuth.instance.signInWithEmailAndPassword(
            email: adminEmail,
            password: storedAdminPassword,
          );
          
        } catch (e) {
          // If admin re-login fails, show error and navigate back to login
          setState(() {
            _isLoading = false;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Admin session expired. Please log in again.'),
              backgroundColor: Colors.red,
            ),
          );
          // Navigate back to login screen
          Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
          return;
        }
        
        setState(() {
          _isLoading = false;
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Cleaner user created successfully! User can now log in with their email and default password: defaultPassword123'),
            backgroundColor: Color(0xFFF16726),
            duration: Duration(seconds: 5),
          ),
        );
        
        // Clear form
        _formKey.currentState!.reset();
        _fullNameController.clear();
        _emailController.clear();
        _phoneController.clear();
        _addressController.clear();
        setState(() {
          _selectedGender = null;
          _selectedStatus = null;
        });
        
      } catch (e) {
        setState(() {
          _isLoading = false;
        });
        
        String errorMessage = 'Error creating user';
        if (e is FirebaseAuthException) {
          switch (e.code) {
            case 'email-already-in-use':
              errorMessage = 'Email is already registered';
              break;
            case 'invalid-email':
              errorMessage = 'Invalid email address';
              break;
            default:
              errorMessage = e.message ?? 'Error creating user';
          }
        }
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        backgroundColor: Color(0xFFF16726),
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios, color: Colors.white, size: 20.w),
          onPressed: () {
            Navigator.pushAndRemoveUntil(
              context,
              MaterialPageRoute(builder: (context) => AdminDashboardView()),
              (route) => false,
            );
          },
        ),
      ),
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: EdgeInsets.all(20.w),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header Section
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(20.w),
                    decoration: BoxDecoration(
                      color: Color(0xFFF16726),
                      borderRadius: BorderRadius.circular(16.r),
                      boxShadow: [
                        BoxShadow(
                          color: Color(0xFFF16726).withOpacity(0.3),
                          blurRadius: 10,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.person_add,
                          color: Colors.white,
                          size: 40.w,
                        ),
                        SizedBox(height: 12.h),
                        Text(
                          'Add Cleaner User',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18.sp,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        SizedBox(height: 8.h),
                        Text(
                          'User will get default password: defaultPassword123',
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.9),
                            fontSize: 12.sp,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        SizedBox(height: 4.h),
                        
                      ],
                    ),
                  ),
                  
                  SizedBox(height: 20.h), // Reduced spacing since no bottom nav
                  
                  // Personal Information Section
                  _buildSectionTitle('Personal Information'),
                  SizedBox(height: 16.h),
                  
                  _buildTextField(
                    controller: _fullNameController,
                    label: 'Full Name',
                    hint: 'Enter full name',
                    icon: Icons.person,
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Please enter full name';
                      }
                      return null;
                    },
                  ),
                  
                  SizedBox(height: 16.h),
                  
                  _buildTextField(
                    controller: _emailController,
                    label: 'Email',
                    hint: 'Enter email address',
                    icon: Icons.email,
                    keyboardType: TextInputType.emailAddress,
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Please enter email';
                      }
                      if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(value)) {
                        return 'Please enter a valid email';
                      }
                      return null;
                    },
                  ),
                  
                                    SizedBox(height: 16.h),
                  
                  // Password Info Section
                  Container(
                    padding: EdgeInsets.all(12.w),
                    decoration: BoxDecoration(
                      color: Color(0xFFF16726).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8.r),
                      border: Border.all(color: Color(0xFFF16726).withOpacity(0.3)),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          color: Color(0xFFF16726),
                          size: 20.w,
                        ),
                        SizedBox(width: 8.w),
                        Expanded(
                          child: Text(
                            'User will receive default password: defaultPassword123',
                            style: TextStyle(
                              color: Color(0xFFF16726),
                              fontSize: 12.sp,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  
                  SizedBox(height: 16.h),
                  
                  // Contact Information Section
                  _buildSectionTitle('Contact Information'),
                  SizedBox(height: 16.h),
                  
                  _buildTextField(
                    controller: _phoneController,
                    label: 'Phone Number',
                    hint: 'Enter phone number',
                    icon: Icons.phone,
                    keyboardType: TextInputType.phone,
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Please enter phone number';
                      }
                      return null;
                    },
                  ),
                  SizedBox(height: 16.h),
                  
                  _buildTextField(
                    controller: _addressController,
                    label: 'Address',
                    hint: 'Enter address',
                    icon: Icons.location_on,
                    maxLines: 3,
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Please enter address';
                      }
                      return null;
                    },
                  ),
                  SizedBox(height: 16.h),
                  
                  // Additional Information Section
                  _buildSectionTitle('Additional Information'),
                  SizedBox(height: 16.h),
                  
                  _buildDropdownField(
                    label: 'Gender',
                    value: _selectedGender,
                    items: ['Male', 'Female', 'Other', 'Not Specified'],
                    onChanged: (value) {
                      setState(() {
                        _selectedGender = value;
                      });
                    },
                    icon: Icons.person_outline,
                  ),
                  SizedBox(height: 16.h),
                  
                  _buildDropdownField(
                    label: 'Status',
                    value: _selectedStatus,
                    items: ['Active', 'Inactive', 'Pending'],
                    onChanged: (value) {
                      setState(() {
                        _selectedStatus = value;
                      });
                    },
                    icon: Icons.verified_user,
                  ),
                  
                  SizedBox(height: 32.h),
                  
                  // Submit Button
                  SizedBox(
                    width: double.infinity,
                    height: 50.h,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _submitForm,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Color(0xFFF16726),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        elevation: 2,
                      ),
                      child: _isLoading
                          ? SizedBox(
                              width: 20.w,
                              height: 20.w,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : Text(
                              'Save',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16.sp,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                    ),
                  ),
                  
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 18.sp,
        fontWeight: FontWeight.bold,
        color: Color(0xFFF16726),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType? keyboardType,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        maxLines: maxLines,
        validator: validator,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          prefixIcon: Icon(icon, color: Color(0xFFF16726), size: 20.w),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12.r),
            borderSide: BorderSide(color: Colors.grey[300]!),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12.r),
            borderSide: BorderSide(color: Colors.grey[300]!),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12.r),
            borderSide: BorderSide(color: Color(0xFFF16726), width: 2),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12.r),
            borderSide: BorderSide(color: Colors.red, width: 2),
          ),
          filled: true,
          fillColor: Colors.white,
          contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
          labelStyle: TextStyle(color: Colors.grey[600]),
          hintStyle: TextStyle(color: Colors.grey[400]),
        ),
      ),
    );
  }

  Widget _buildDropdownField({
    required String label,
    required String? value,
    required List<String> items,
    required Function(String?) onChanged,
    required IconData icon,
    String? Function(String?)? validator,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: DropdownButtonFormField<String>(
        value: value,
        items: items.map((String item) {
          return DropdownMenuItem<String>(
            value: item,
            child: Text(item),
          );
        }).toList(),
        onChanged: onChanged,
        validator: validator,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: Color(0xFFF16726), size: 20.w),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12.r),
            borderSide: BorderSide(color: Colors.grey[300]!),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12.r),
            borderSide: BorderSide(color: Colors.grey[300]!),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12.r),
            borderSide: BorderSide(color: Color(0xFFF16726), width: 2),
          ),
          filled: true,
          fillColor: Colors.white,
          contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
          labelStyle: TextStyle(color: Colors.grey[600]),
        ),
        icon: Icon(Icons.arrow_drop_down, color: Color(0xFFF16726)),
        dropdownColor: Colors.white,
        style: TextStyle(color: Colors.black87, fontSize: 14.sp),
      ),
    );
  }
}
