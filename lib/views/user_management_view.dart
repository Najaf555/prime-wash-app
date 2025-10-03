import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

class UserManagementView extends StatefulWidget {
  const UserManagementView({super.key});

  @override
  State<UserManagementView> createState() => _UserManagementViewState();
}

class _UserManagementViewState extends State<UserManagementView> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  
  bool _isLoading = false;
  bool _isEditing = false;
  String? _editingUserId;
  String _selectedUserType = 'user';
  String _selectedGender = 'Male';
  String _selectedStatus = 'Active';

  final List<String> _userTypes = ['user', 'Cleaner', 'admin'];
  final List<String> _genders = ['Male', 'Female', 'Other'];
  final List<String> _statuses = ['Active', 'Inactive', 'Suspended'];

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  void _clearForm() {
    _nameController.clear();
    _emailController.clear();
    _phoneController.clear();
    _addressController.clear();
    setState(() {
      _isEditing = false;
      _editingUserId = null;
      _selectedUserType = 'user';
      _selectedGender = 'Male';
      _selectedStatus = 'Active';
    });
  }

  void _editUser(String userId, Map<String, dynamic> userData) {
    // Debug: Print the userType value
    print('Editing user with userType: ${userData['userType']}');
    print('Available userTypes: $_userTypes');
    
    // Clean and validate the userType
    String userType = (userData['userType'] ?? 'user').toString().trim();
    if (!_userTypes.contains(userType)) {
      print('Warning: userType "$userType" not found in $_userTypes, defaulting to "user"');
      userType = 'user';
    }
    
    setState(() {
      _isEditing = true;
      _editingUserId = userId;
      _nameController.text = userData['fullName'] ?? '';
      _emailController.text = userData['email'] ?? '';
      _phoneController.text = userData['phone'] ?? '';
      _addressController.text = userData['address'] ?? '';
      _selectedUserType = userType;
      _selectedGender = userData['gender'] ?? 'Male';
      _selectedStatus = userData['status'] ?? 'Active';
    });
  }

  Future<void> _deleteUser(String userId, String userName) async {
    // Show confirmation dialog
    bool? confirm = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text('Delete User'),
          content: Text('Are you sure you want to delete "$userName"? This will remove the user from both the database and Firebase Authentication.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirm == true) {
      setState(() => _isLoading = true);
      try {
        // First, get the user's data from Firestore
        DocumentSnapshot userDoc = await FirebaseFirestore.instance.collection('users').doc(userId).get();
        Map<String, dynamic>? userData = userDoc.data() as Map<String, dynamic>?;
        String? userEmail = userData?['email'];
        String? userUid = userData?['uid'];
        
        // Delete from Firestore first
        await FirebaseFirestore.instance.collection('users').doc(userId).delete();
        
        // Attempt to delete from Firebase Authentication
        bool authDeleted = false;
        String authDeletionInfo = '';
        
        if (userUid != null && userEmail != null) {
          try {
            // Call Cloud Function to delete from Firebase Auth
            authDeleted = await _deleteUserFromAuth(userUid, userEmail);
            
            if (authDeleted) {
              authDeletionInfo = '\n\n✅ User successfully deleted from Firebase Authentication.';
            } else {
              authDeletionInfo = '\n\n⚠️ User deleted from database but Firebase Auth deletion failed.\nUID: $userUid\nEmail: $userEmail\n\nPlease delete manually from Firebase Console > Authentication > Users.';
            }
            
            // Log the information for admin reference
            print('=== USER DELETION INFO ===');
            print('User deleted from Firestore: $userName');
            print('Firebase Auth UID: $userUid');
            print('Firebase Auth Email: $userEmail');
            print('Auth deletion successful: $authDeleted');
            print('==========================');
            
          } catch (authError) {
            print('Error with Firebase Auth deletion: $authError');
            authDeletionInfo = '\n\n❌ Error deleting from Firebase Auth.\nUID: $userUid\nEmail: $userEmail\n\nPlease delete manually from Firebase Console > Authentication > Users.';
          }
        }
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('User deleted from database successfully!$authDeletionInfo'),
              backgroundColor: authDeleted ? Colors.green : Colors.orange,
              duration: Duration(seconds: 6),
              action: SnackBarAction(
                label: 'Dismiss',
                textColor: Colors.white,
                onPressed: () {
                  ScaffoldMessenger.of(context).hideCurrentSnackBar();
                },
              ),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to delete user: $e'), backgroundColor: Colors.red),
          );
        }
      } finally {
        if (mounted) {
          setState(() => _isLoading = false);
        }
      }
    }
  }

  Future<bool> _deleteUserFromAuth(String userUid, String userEmail) async {
    try {
      final functions = FirebaseFunctions.instance;
      final result = await functions.httpsCallable('deleteUser').call({
        'uid': userUid,
        'email': userEmail,
      });
      return result.data['success'] == true;
    } catch (e) {
      print('Error calling Cloud Function: $e');
      return false;
    }
  }

  void _saveUser() async {
    if (_formKey.currentState!.validate()) {
      setState(() => _isLoading = true);
      try {
        Map<String, dynamic> userData = {
          'fullName': _nameController.text.trim(),
          'email': _emailController.text.trim(),
          'phone': _phoneController.text.trim(),
          'address': _addressController.text.trim(),
          'userType': _selectedUserType,
          'gender': _selectedGender,
          'status': _selectedStatus,
          'updatedAt': FieldValue.serverTimestamp(),
        };

        if (_isEditing && _editingUserId != null) {
          // Update existing user
          await FirebaseFirestore.instance.collection('users').doc(_editingUserId).update(userData);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('User updated successfully!'), backgroundColor: Colors.green),
          );
        } else {
          // Add new user
          userData['createdAt'] = FieldValue.serverTimestamp();
          await FirebaseFirestore.instance.collection('users').add(userData);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('User saved successfully!'), backgroundColor: Colors.green),
          );
        }
        
        _clearForm();
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save user: $e'), backgroundColor: Colors.red),
        );
      } finally {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit User' : 'User Management', 
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20.sp, color: Colors.white)),
        centerTitle: true,
        backgroundColor: const Color(0xFFF16726),
        elevation: 0,
        iconTheme: IconThemeData(color: Colors.white),
        actions: [
          if (_isEditing)
            IconButton(
              icon: Icon(Icons.close, color: Colors.white),
              onPressed: _clearForm,
            ),
        ],
      ),
      body: _isEditing 
        ? _buildEditForm()
        : _buildUsersList(),
    );
  }

  Widget _buildEditForm() {
    return SingleChildScrollView(
      padding: EdgeInsets.all(20.w),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildTextField(
              controller: _nameController,
              label: 'Full Name',
              hint: 'Enter full name',
              icon: Icons.person,
              validator: (value) => value == null || value.isEmpty ? 'Please enter full name' : null,
            ),
            SizedBox(height: 16.h),
            _buildTextField(
              controller: _emailController,
              label: 'Email',
              hint: 'Enter email address',
              icon: Icons.email,
              keyboardType: TextInputType.emailAddress,
              validator: (value) => value == null || value.isEmpty ? 'Please enter email' : null,
            ),
            SizedBox(height: 16.h),
            _buildTextField(
              controller: _phoneController,
              label: 'Phone',
              hint: 'Enter phone number',
              icon: Icons.phone,
              keyboardType: TextInputType.phone,
            ),
            SizedBox(height: 16.h),
            _buildTextField(
              controller: _addressController,
              label: 'Address',
              hint: 'Enter address',
              icon: Icons.location_on,
              maxLines: 2,
            ),
            SizedBox(height: 16.h),
            _buildDropdown(
              label: 'User Type',
              value: _selectedUserType,
              items: _userTypes,
              onChanged: (value) => setState(() => _selectedUserType = value!),
              icon: Icons.category,
            ),
            SizedBox(height: 16.h),
            _buildDropdown(
              label: 'Gender',
              value: _selectedGender,
              items: _genders,
              onChanged: (value) => setState(() => _selectedGender = value!),
              icon: Icons.person_outline,
            ),
            SizedBox(height: 16.h),
            _buildDropdown(
              label: 'Status',
              value: _selectedStatus,
              items: _statuses,
              onChanged: (value) => setState(() => _selectedStatus = value!),
              icon: Icons.info_outline,
            ),
            SizedBox(height: 24.h),
            SizedBox(
              width: double.infinity,
              height: 48.h,
              child: ElevatedButton.icon(
                icon: Icon(_isLoading ? Icons.hourglass_empty : (_editingUserId != null ? Icons.update : Icons.save_alt), size: 22.w),
                label: Text(_isLoading ? 'Processing...' : (_editingUserId != null ? 'Update User' : 'Save User'), 
                  style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold, color: Colors.white)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFF16726),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                ),
                onPressed: _isLoading ? null : _saveUser,
              ),
            ),
          ],
        ),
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

  Widget _buildDropdown({
    required String label,
    required String value,
    required List<String> items,
    required Function(String?) onChanged,
    required IconData icon,
  }) {
    // Ensure the value exists in the items list, otherwise use the first item
    String selectedValue = items.contains(value) ? value : items.isNotEmpty ? items.first : '';
    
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
        value: selectedValue.isEmpty ? null : selectedValue,
        items: items.map((String item) {
          return DropdownMenuItem<String>(
            value: item,
            child: Text(item),
          );
        }).toList(),
        onChanged: onChanged,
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
      ),
    );
  }

  Widget _buildUsersList() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.all(20.w),
          child: Text('All Users', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18.sp, color: Color(0xFFF16726))),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('users').orderBy('createdAt', descending: true).snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return Center(child: CircularProgressIndicator(color: Color(0xFFF16726)));
              }
              
              if (snapshot.hasError) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.error_outline, size: 64.w, color: Colors.red),
                      SizedBox(height: 16.h),
                      Text('Error loading users', style: TextStyle(fontSize: 16.sp, color: Colors.red)),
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
                      Icon(Icons.people_outline, size: 64.w, color: Colors.grey),
                      SizedBox(height: 16.h),
                      Text('No users found', style: TextStyle(fontSize: 18.sp, color: Colors.grey)),
                      SizedBox(height: 8.h),
                      Text('Add some users to get started', style: TextStyle(fontSize: 14.sp, color: Colors.grey.shade500)),
                    ],
                  ),
                );
              }

              return ListView.builder(
                padding: EdgeInsets.symmetric(horizontal: 20.w),
                itemCount: docs.length,
                itemBuilder: (context, index) {
                  final doc = docs[index];
                  final data = doc.data() as Map<String, dynamic>?;
                  final name = data?['fullName'] ?? 'Unknown User';
                  final email = data?['email'] ?? 'No email';
                  final userType = data?['userType'] ?? 'user';
                  final status = data?['status'] ?? 'Active';
                  final createdAt = data?['createdAt'] as Timestamp?;
                  
                  return Card(
                    margin: EdgeInsets.only(bottom: 12.h),
                    elevation: 2,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                    child: Padding(
                      padding: EdgeInsets.all(16.w),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 20.r,
                                backgroundColor: Color(0xFFF16726),
                                child: Text(
                                  name.isNotEmpty ? name[0].toUpperCase() : 'U',
                                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                ),
                              ),
                              SizedBox(width: 12.w),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name,
                                      style: TextStyle(
                                        fontSize: 16.sp,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFFF16726),
                                      ),
                                    ),
                                    SizedBox(height: 4.h),
                                    Text(
                                      email,
                                      style: TextStyle(
                                        fontSize: 14.sp,
                                        color: Colors.grey.shade600,
                                      ),
                                    ),
                                    SizedBox(height: 4.h),
                                    Row(
                                      children: [
                                        Container(
                                          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
                                          decoration: BoxDecoration(
                                            color: _getUserTypeColor(userType),
                                            borderRadius: BorderRadius.circular(12.r),
                                          ),
                                          child: Text(
                                            userType.toUpperCase(),
                                            style: TextStyle(fontSize: 10.sp, color: Colors.white, fontWeight: FontWeight.bold),
                                          ),
                                        ),
                                        SizedBox(width: 8.w),
                                        Container(
                                          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
                                          decoration: BoxDecoration(
                                            color: _getStatusColor(status),
                                            borderRadius: BorderRadius.circular(12.r),
                                          ),
                                          child: Text(
                                            status,
                                            style: TextStyle(fontSize: 10.sp, color: Colors.white, fontWeight: FontWeight.bold),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              PopupMenuButton<String>(
                                icon: Icon(Icons.more_vert, color: Color(0xFFF16726)),
                                onSelected: (value) {
                                  if (value == 'edit') {
                                    _editUser(doc.id, data ?? {});
                                  } else if (value == 'delete') {
                                    _deleteUser(doc.id, name);
                                  }
                                },
                                itemBuilder: (BuildContext context) => [
                                  PopupMenuItem<String>(
                                    value: 'edit',
                                    child: Row(
                                      children: [
                                        Icon(Icons.edit, color: Color(0xFFF16726)),
                                        SizedBox(width: 8.w),
                                        Text('Edit'),
                                      ],
                                    ),
                                  ),
                                  PopupMenuItem<String>(
                                    value: 'delete',
                                    child: Row(
                                      children: [
                                        Icon(Icons.delete, color: Colors.red),
                                        SizedBox(width: 8.w),
                                        Text('Delete', style: TextStyle(color: Colors.red)),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Color _getUserTypeColor(String userType) {
    switch (userType.toLowerCase()) {
      case 'admin':
        return Colors.red;
      case 'cleaner':
        return Colors.blue;
      case 'user':
      default:
        return Colors.green;
    }
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'active':
        return Colors.green;
      case 'inactive':
        return Colors.grey;
      case 'suspended':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }
} 