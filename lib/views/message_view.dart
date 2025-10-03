import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'home_view.dart';
import '../widget/bottom_nav_bar.dart';
import 'notification_view.dart';
import 'user_profile.dart';
import 'chat_view.dart';

class MessageView extends StatefulWidget {
  final bool isAdmin;
  const MessageView({super.key, this.isAdmin = false});

  @override
  State<MessageView> createState() => _MessageViewState();
}

class _MessageViewState extends State<MessageView> with SingleTickerProviderStateMixin {
  double _dragOffset = 0.0;
  bool _isDragging = false;
  final double _swipeThreshold = 80.0;
  int _selectedIndex = 1; // Message tab is selected

  final double _containerWidth = 327; // width of the swipe container in logical pixels
  final double _buttonWidth = 40; // width of the arrow button
  final double _buttonLeftMargin = 12; // left margin of the button
  final double _rightPaddingAfterText = 24; // space after the text before the edge

  double get _maxDragOffset => _containerWidth - _buttonWidth - _buttonLeftMargin - _rightPaddingAfterText;

  void _onHorizontalDragUpdate(DragUpdateDetails details) {
    setState(() {
      _isDragging = true;
      _dragOffset = (details.primaryDelta ?? 0) + _dragOffset;
      if (_dragOffset < 0) _dragOffset = 0;
      if (_dragOffset > _maxDragOffset) _dragOffset = _maxDragOffset;
    });
  }

  void _onHorizontalDragEnd(DragEndDetails details) async {
    if (_dragOffset > _swipeThreshold) {
      try {
        // Get current user
        final user = FirebaseAuth.instance.currentUser;
        if (user != null) {
          // Check if chat already exists for this user
          await _checkAndCreateChatIfNeeded(user.uid);
        }
        
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => ChatView()),
        );
        setState(() {
          _dragOffset = 0;
          _isDragging = false;
        });
      } catch (e) {
        print('Error handling chat: $e');
        // Still navigate to chat even if Firestore fails
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => ChatView()),
        );
        setState(() {
          _dragOffset = 0;
          _isDragging = false;
        });
      }
    } else {
      setState(() {
        _dragOffset = 0;
        _isDragging = false;
      });
    }
  }

  Future<void> _checkAndCreateChatIfNeeded(String userId) async {
    try {
      print('Checking if chat exists for user: $userId');
      
      // Check if a chat already exists for this user
      final existingChatQuery = await FirebaseFirestore.instance
          .collection('chats')
          .where('userId', isEqualTo: userId)
          .limit(1)
          .get();
      
      if (existingChatQuery.docs.isNotEmpty) {
        // Chat already exists, don't create a new one
        final existingChat = existingChatQuery.docs.first;
        print('Existing chat found: ${existingChat.id}');
        
        // Removed SnackBar notification for better UX
        return;
      }
      
      // No existing chat found, create a new one
      print('No existing chat found, creating new chat...');
      await _createChatCollection(userId);
      
    } catch (e) {
      print('Error checking/creating chat: $e');
      throw e;
    }
  }

  Future<void> _createChatCollection(String userId) async {
    try {
      // Get user data from Firestore
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .get();
      
      if (userDoc.exists) {
        final userData = userDoc.data() as Map<String, dynamic>;
        final userName = userData['fullName'] ?? 'User';
        final userEmail = userData['email'] ?? '';
        
        // Create only one chat document in the chats collection
        final chatDocRef = await FirebaseFirestore.instance
            .collection('chats')
            .add({
          'userId': userId,
          'userName': userName,
          'userEmail': userEmail,
          'createdAt': FieldValue.serverTimestamp(),
          'lastMessage': 'Chat started',
          'lastMessageTime': FieldValue.serverTimestamp(),
          'isActive': true,
          'unreadCount': 0,
          'hasUserResponded': false, // Track if user has sent their first message
        });
        
        // Create initial admin message in the messages subcollection
        await FirebaseFirestore.instance
            .collection('chats')
            .doc(chatDocRef.id)
            .collection('messages')
            .add({
          'text': 'Hello! How can I help you today?',
          'senderType': 'admin',
          'senderName': 'Admin',
          'senderId': 'admin',
          'timestamp': FieldValue.serverTimestamp(),
          'isRead': false,
        });
        
        print('Chat collection created successfully with ID: ${chatDocRef.id}');
        
        // Show success message
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Chat started successfully!'),
            backgroundColor: Color(0xFF28A9BF),
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      print('Error creating chat collection: $e');
      throw e;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Text('Messages', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 22.sp)),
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
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 32.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Greeting
                Row(
                  children: [
                    Text('Hi ', style: TextStyle(fontSize: 26.sp, fontWeight: FontWeight.bold)),
                    Text('Jamal!', style: TextStyle(fontSize: 26.sp, fontWeight: FontWeight.bold, color: Color(0xFF23A6B7))),
                  ],
                ),
                SizedBox(height: 4.h),
                Text('Start a conversation if you have any questions', style: TextStyle(color: Colors.black54, fontSize: 15.sp)),
                SizedBox(height: 12.h),
                Divider(thickness: 1.h, color: Colors.black12),
                SizedBox(height: 32.h),
                // Orange card
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4.w),
                  child: SizedBox(
                    width: 381.w,
                    height: 237.h,
                    child: Container(
                      padding: EdgeInsets.symmetric(vertical: 28.h, horizontal: 18.w),
                      decoration: BoxDecoration(
                        color: Color(0xFFE86B2A),
                        borderRadius: BorderRadius.circular(28.r),
                      ),
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Text('Start Another Conversation', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18.sp)),
                            SizedBox(height: 18.h),
                            Row(
                              children: [
                                // User avatar
                                CircleAvatar(
                                  radius: 32.r,
                                  backgroundImage: AssetImage('assets/images/user1.png'),
                                ),
                                SizedBox(width: 16.w),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Usual Reply Time', style: TextStyle(color: Colors.white, fontSize: 15.sp)),
                                    SizedBox(height: 4.h),
                                    Row(
                                      children: [
                                        Icon(Icons.access_time, color: Colors.white, size: 16.sp),
                                        SizedBox(width: 6.w),
                                        Text('Under 10 Mins', style: TextStyle(color: Colors.white, fontSize: 13.sp)),
                                      ],
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            SizedBox(height: 24.h),
                            // Swipe button with animation
                            Container(
                              width: 327.w,
                              height: 46.h,
                              decoration: BoxDecoration(
                                color: const Color(0xFFEAF6F8),
                                borderRadius: BorderRadius.circular(28.r),
                              ),
                              child: Row(
                                children: [
                                  GestureDetector(
                                    onHorizontalDragUpdate: _onHorizontalDragUpdate,
                                    onHorizontalDragEnd: _onHorizontalDragEnd,
                                    child: AnimatedContainer(
                                      duration: Duration(milliseconds: _isDragging ? 0 : 300),
                                      curve: Curves.easeOut,
                                      transform: Matrix4.translationValues(_dragOffset, 0, 0),
                                      width: 40.w,
                                      height: 40.h,
                                      margin: EdgeInsets.only(left: 12.w),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF23A6B7),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(Icons.arrow_forward, color: Colors.white, size: 28.sp),
                                    ),
                                  ),
                                  SizedBox(width: 18.w),
                                  Text('Swipe to start New chat', style: TextStyle(color: Color(0xFF1A1A1A), fontWeight: FontWeight.w500, fontSize: 15.sp)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(height: 32.h),
                const Expanded(child: SizedBox()),
              ],
            ),
          ),
          // Bottom Navigation Bar
          Positioned(
            left: 19.w,
            right: 19.w,
            bottom: 8.h,
            child: BottomNavBar(
              selectedIndex: 1, // Always show message as selected
              onItemTapped: (index) {
                if (index == 0) {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (context) => HomeView(isAdmin: widget.isAdmin)),
                  );
                } else if (index == 1) {
                  // Already on message view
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
        ],
      ),
    );
  }
}

class ChatScreen extends StatelessWidget {
  final bool isAdmin;
  const ChatScreen({super.key, required this.isAdmin});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('Chat', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
        centerTitle: true,
      ),
      body: Center(
        child: Text('Chat functionality will be here'),
      ),
    );
  }
}
