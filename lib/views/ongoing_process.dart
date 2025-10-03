import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'Incoming_view.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:io';
import '../widget/cleaner_bottom_nav_bar.dart';
import 'message_view.dart';
import 'notification_view.dart';
import 'user_profile.dart';
import 'cleaner_dashboard_view.dart';
import 'inventory_view.dart';

class OngoingProcessView extends StatefulWidget {
  final bool isAdmin;
  final String? taskDescription;
  final String? taskLocation;
  final Map<String, dynamic>? taskData;
  const OngoingProcessView({
    super.key, 
    this.isAdmin = false, 
    this.taskDescription, 
    this.taskLocation,
    this.taskData
  });

  @override
  State<OngoingProcessView> createState() => _OngoingProcessViewState();
}

class _OngoingProcessViewState extends State<OngoingProcessView> {
  final ImagePicker _picker = ImagePicker();
  XFile? _preConditionImage;
  XFile? _postConditionImage;
  final TextEditingController _notesController = TextEditingController();
  bool _isLoading = false;
  
  // Bottom navigation for cleaner
  int _bottomNavSelectedIndex = 1; // Jobs tab selected (index 1)

  Future<void> _pickImage(BuildContext context, ImageSource source, String imageType) async {
    final XFile? image = await _picker.pickImage(source: source);
    if (image != null) {
      setState(() {
        if (imageType == 'pre') {
          _preConditionImage = image;
        } else if (imageType == 'post') {
          _postConditionImage = image;
        }
      });
    }
    Navigator.pop(context);
  }

  /// Upload image to Firebase Storage and return URL
  Future<String?> _uploadImageToStorage(XFile image, String imageType) async {
    try {
      final taskId = widget.taskData?['taskId'] ?? 'unknown_task';
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = '${taskId}_${imageType}_$timestamp.jpg';
      
      final storageRef = FirebaseStorage.instance
          .ref()
          .child('task_images')
          .child(fileName);
      
      final uploadTask = storageRef.putFile(File(image.path));
      final snapshot = await uploadTask;
      final downloadUrl = await snapshot.ref.getDownloadURL();
      
      print('✅ Image uploaded successfully: $downloadUrl');
      return downloadUrl;
    } catch (e) {
      print('❌ Error uploading image: $e');
      return null;
    }
  }

  /// Save task completion data to Firestore
  Future<void> _completeTask() async {
    if (widget.taskData == null) {
      _showErrorMessage('Task data not available');
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final taskId = widget.taskData!['taskId'];
      final subscriptionId = widget.taskData!['subscriptionId'];
      
      List<String> preConditionUrls = [];
      List<String> postConditionUrls = [];
      
      // Upload pre-condition image if selected
      if (_preConditionImage != null) {
        final preUrl = await _uploadImageToStorage(_preConditionImage!, 'pre_condition');
        if (preUrl != null) {
          preConditionUrls.add(preUrl);
        }
      }
      
      // Upload post-condition image if selected
      if (_postConditionImage != null) {
        final postUrl = await _uploadImageToStorage(_postConditionImage!, 'post_condition');
        if (postUrl != null) {
          postConditionUrls.add(postUrl);
        }
      }
      
      // Update task in Firestore
      await FirebaseFirestore.instance
          .collection('subscriptions')
          .doc(subscriptionId)
          .collection('tasks')
          .doc(taskId)
          .update({
        'pre_condition_img': preConditionUrls,
        'post_condition_img': postConditionUrls,
        'notes': _notesController.text.trim(),
        'status': 'completed',
        'completedAt': FieldValue.serverTimestamp(),
      });
      
      _showSuccessMessage('Task completed successfully!');
      
      // Navigate back to job management
      Navigator.of(context).popUntil((route) => route.isFirst);
      
    } catch (e) {
      print('❌ Error completing task: $e');
      _showErrorMessage('Error completing task: $e');
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  /// Show success message
  void _showSuccessMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green,
        duration: Duration(seconds: 3),
      ),
    );
  }

  /// Show error message
  void _showErrorMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        duration: Duration(seconds: 3),
      ),
    );
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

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
          'Ongoing',
          style: TextStyle(
            color: Color(0xFF444750),
            fontWeight: FontWeight.w500,
            fontSize: 20.sp,
          ),
        ),
        centerTitle: true,
      ),
      backgroundColor: Colors.white,
      resizeToAvoidBottomInset: false, // Keep nav bar fixed when keyboard opens
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20.w, 8.h, 20.w, 100.h), // Add bottom padding for nav bar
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
                    widget.taskDescription ?? '1x Cleaning Per Week Evening 5pm - 10 Small car',
                    style: TextStyle(fontSize: 12.sp, color: Color(0xFF444750)),
                  ),
                  SizedBox(height: 8.h),
                  Text(
                    'Location',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.sp, color: Color(0xFF444750)),
                  ),
                  SizedBox(height: 2.h),
                  Text(
                    widget.taskLocation ?? 'Dubai car parking 7242',
                    style: TextStyle(fontSize: 12.sp, color: Color(0xFF444750)),
                  ),
                  SizedBox(height: 16.h),
                  Text(
                    'Weeks',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.sp, color: Color(0xFF444750)),
                  ),
                  SizedBox(height: 8.h),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.start,
                    children: [
                      _weekStep('1/5', true),
                      SizedBox(width: 8.w),
                      GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (context) => const IncomingView()),
                          );
                        },
                        child: _weekStep('2/5', false),
                      ),
                      SizedBox(width: 8.w),
                      GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (context) => const IncomingView()),
                          );
                        },
                        child: _weekStep('3/5', false),
                      ),
                      SizedBox(width: 8.w),
                      GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (context) => const IncomingView()),
                          );
                        },
                        child: _weekStep('4/5', false),
                      ),
                    ],
                  ),
                  SizedBox(height: 20.h),
                  Text(
                    'Pre condition',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.sp, color: Color(0xFF444750)),
                  ),
                  Text(
                    'Car image before Washing',
                    style: TextStyle(fontSize: 10.sp, color: Color(0xFF444750)),
                  ),
                  SizedBox(height: 8.h),
                  Row(
                    children: [
                      _imageBox('pre'),
                      SizedBox(width: 12.w),
                      _addImageBox(context: context, imageType: 'pre'),
                    ],
                  ),
                  SizedBox(height: 20.h),
                  Text(
                    'Post Condition',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.sp, color: Color(0xFF444750)),
                  ),
                  Text(
                    'Car image After Washing',
                    style: TextStyle(fontSize: 10.sp, color: Color(0xFF444750)),
                  ),
                  SizedBox(height: 8.h),
                  Row(
                    children: [
                      _imageBox('post'),
                      SizedBox(width: 12.w),
                      _addImageBox(context: context, imageType: 'post'),
                    ],
                  ),
                  SizedBox(height: 20.h),
                  Text(
                    'Notes',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.sp, color: Color(0xFF444750)),
                  ),
                  Text(
                    'Write any Pointers if any',
                    style: TextStyle(fontSize: 10.sp, color: Color(0xFF444750)),
                  ),
                  SizedBox(height: 8.h),
                  Container(
                    height: 70.h,
                    decoration: BoxDecoration(
                      border: Border.all(color: Color(0xFFF06627), width: 1.2),
                      borderRadius: BorderRadius.circular(8.r),
                    ),
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8.w),
                      child: TextField(
                        controller: _notesController,
                        maxLines: null,
                        style: TextStyle(fontSize: 12.sp),
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          hintText: 'Write any notes or observations...',
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: 32.h),
                  Center(
                    child: SizedBox(
                      width: double.infinity,
                      height: 48.h,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Color(0xFF23A6B7),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24.r),
                          ),
                        ),
                        onPressed: _isLoading ? null : _completeTask,
                        child: Text(
                          'Complete Job',
                          style: TextStyle(fontSize: 16.sp, color: Colors.white, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: 16.h),
                ],
              ),
      ),
      bottomNavigationBar: Container(
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
        child: CleanerBottomNavBar(
          selectedIndex: _bottomNavSelectedIndex,
          onItemTapped: _navigateToCleanerScreen,
        ),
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
      case 1: // Jobs - Current screen (ongoing process is part of jobs flow)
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



  Widget _weekStep(String text, bool selected) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 18.w, vertical: 6.h),
      decoration: BoxDecoration(
        color: selected ? Color(0xFFF06627) : Colors.transparent,
        border: Border.all(color: Color(0xFFF06627), width: 1.2),
        borderRadius: BorderRadius.circular(16.r),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: selected ? Colors.white : Color(0xFFF06627),
          fontWeight: FontWeight.w600,
          fontSize: 14.sp,
        ),
      ),
    );
  }

  Widget _imageBox(String imageType) {
    XFile? selectedImage = imageType == 'pre' ? _preConditionImage : _postConditionImage;
    
    return Container(
      width: 80.w,
      height: 70.w,
      decoration: BoxDecoration(
        color: Colors.grey.shade300,
        borderRadius: BorderRadius.circular(8.r),
        image: selectedImage != null 
          ? DecorationImage(
              image: FileImage(File(selectedImage.path)),
              fit: BoxFit.cover,
            )
          : null,
      ),
      child: selectedImage == null 
        ? Center(
            child: Icon(
              Icons.image_outlined,
              color: Colors.grey.shade600,
              size: 24.sp,
            ),
          )
        : null,
    );
  }

  Widget _addImageBox({BuildContext? context, required String imageType}) {
    return GestureDetector(
      onTap: () {
        if (context != null) {
          showModalBottomSheet(
            context: context,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
            ),
            builder: (ctx) {
              return SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListTile(
                      title: Center(child: Text('Photo Gallery', style: TextStyle(fontSize: 16.sp))),
                      onTap: () => _pickImage(ctx, ImageSource.gallery, imageType),
                    ),
                    ListTile(
                      title: Center(child: Text('Camera', style: TextStyle(fontSize: 16.sp))),
                      onTap: () => _pickImage(ctx, ImageSource.camera, imageType),
                    ),
                    ListTile(
                      title: Center(child: Text('Cancel', style: TextStyle(fontSize: 16.sp, color: Colors.blue))),
                      onTap: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
              );
            },
          );
        }
      },
      child: Container(
        width: 80.w,
        height: 70.w,
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade400, width: 1.2),
          borderRadius: BorderRadius.circular(8.r),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.camera_alt_outlined, color: Colors.black, size: 28.sp),
            SizedBox(height: 4.h),
            Text('Add image', style: TextStyle(fontSize: 10.sp, color: Colors.black)),
          ],
        ),
      ),
    );
  }
}
