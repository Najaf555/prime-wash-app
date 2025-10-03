import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'admin_chat_view.dart';

class ConversationView extends StatefulWidget {
  final bool isAdmin;
  const ConversationView({super.key, this.isAdmin = false});

  @override
  State<ConversationView> createState() => _ConversationViewState();
}

class _ConversationViewState extends State<ConversationView> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _messageController = TextEditingController();
  String _searchQuery = '';
  String? _selectedConversationId;
  final ScrollController _scrollController = ScrollController();

  final Color avatarColor = Color(0xFF26B6C6); // Teal/cyan as in screenshot
  final Color unreadBadgeColor = Color(0xFFF16726); // Orange
  final Color searchBorderColor = Color(0xFF28A9BF); // Blue
  final Color dividerColor = Color(0xFFE0E0E0); // Light gray for divider

  @override
  void dispose() {
    _searchController.dispose();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _sendMessage() {
    if (_messageController.text.trim().isEmpty || _selectedConversationId == null) return;

    // For UI demo purposes, just clear the input
    _messageController.clear();
    
    // Show a demo message
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Message sent! (Backend implementation pending)'),
        backgroundColor: Color(0xFF23A6B7),
        duration: Duration(seconds: 2),
      ),
    );
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Row(
        children: [
          // Left panel - Conversation list (now takes full width)
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                border: Border(
                  right: BorderSide(color: Colors.grey.shade300, width: 1),
                ),
              ),
              child: Column(
                children: [
                  // Back arrow
                  Container(
                    padding: EdgeInsets.only(left: 16.w, top: 16.h, bottom: 8.h),
                    alignment: Alignment.centerLeft,
                    child: IconButton(
                      icon: Icon(Icons.arrow_back, color: Colors.black, size: 28.w),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  // Search bar
                  Container(
                    padding: EdgeInsets.all(16.w),
                    child: TextField(
                      controller: _searchController,
                      onChanged: (value) {
                        setState(() {
                          _searchQuery = value;
                        });
                      },
                      decoration: InputDecoration(
                        hintText: 'Search conversations...',
                        prefixIcon: Icon(Icons.search, color: Colors.grey),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12.r),
                          borderSide: BorderSide(color: searchBorderColor, width: 1.5),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12.r),
                          borderSide: BorderSide(color: searchBorderColor, width: 1.5),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12.r),
                          borderSide: BorderSide(color: searchBorderColor, width: 2),
                        ),
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: EdgeInsets.symmetric(vertical: 0, horizontal: 0),
                      ),
                      style: TextStyle(fontSize: 16.sp),
                    ),
                  ),
                  // Conversation list
                  Expanded(
                    child: _buildConversationList(),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConversationList() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('chats')
          .orderBy('lastMessageTime', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Text(
              'Error loading conversations: ${snapshot.error}',
              style: TextStyle(color: Colors.red),
            ),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(
            child: CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF28A9BF)),
            ),
          );
        }

        final conversations = snapshot.data?.docs ?? [];
        
        // Filter conversations based on search query
        final filteredConversations = conversations.where((doc) {
          final data = doc.data() as Map<String, dynamic>;
          final userName = (data['userName'] ?? '').toString().toLowerCase();
          final lastMessage = (data['lastMessage'] ?? '').toString().toLowerCase();
          return userName.contains(_searchQuery.toLowerCase()) ||
                 lastMessage.contains(_searchQuery.toLowerCase());
        }).toList();

        if (filteredConversations.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.chat_bubble_outline, size: 64.w, color: Colors.grey),
                SizedBox(height: 16.h),
                Text(
                  conversations.isEmpty ? 'No conversations yet' : 'No conversations found',
                  style: TextStyle(fontSize: 16.sp, color: Colors.grey),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          itemCount: filteredConversations.length,
          itemBuilder: (context, index) {
            final conversation = filteredConversations[index];
            final data = conversation.data() as Map<String, dynamic>;
            final isSelected = _selectedConversationId == conversation.id;
            final userName = data['userName'] ?? 'User';
            final lastMessage = data['lastMessage'] ?? '';
            final lastMessageTime = data['lastMessageTime'] as Timestamp?;
            final unreadCount = data['unreadCount'] ?? 0;
            final isOnline = data['isOnline'] ?? false;
            final userEmail = data['userEmail'] ?? '';
            final userType = data['userType'] ?? 'user'; // Get user type (user, cleaner, admin)

            return GestureDetector(
              onTap: () {
                // Navigate to AdminChatView when admin taps on a conversation
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => AdminChatView(
                      chatId: conversation.id,
                      userName: userName,
                      userEmail: userEmail,
                      userType: userType, // Pass userType to AdminChatView
                    ),
                  ),
                );
              },
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
                decoration: BoxDecoration(
                  color: isSelected ? Color(0xFF23A6B7).withOpacity(0.08) : Colors.transparent,
                  border: Border(
                    bottom: BorderSide(color: dividerColor, width: 1),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Non-functional avatar - prevents tap events
                    GestureDetector(
                      onTap: () {
                        // Do nothing - avatar is non-functional
                      },
                      child: Stack(
                        children: [
                          CircleAvatar(
                            radius: 22.r,
                            backgroundColor: userType == 'cleaner' ? Color(0xFFE86B2A) : avatarColor,
                            child: userType == 'cleaner' 
                                ? Icon(
                                    Icons.cleaning_services,
                                    color: Colors.white,
                                    size: 20.w,
                                  )
                                : Text(
                                    userName.isNotEmpty ? userName[0].toUpperCase() : 'U',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 18.sp,
                                    ),
                                  ),
                          ),
                          if (isOnline)
                            Positioned(
                              right: 2.w,
                              bottom: 2.h,
                              child: Container(
                                width: 9.w,
                                height: 9.h,
                                decoration: BoxDecoration(
                                  color: Colors.green,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.white, width: 1.5),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    userName,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15.sp,
                                      color: Colors.black,
                                    ),
                                  ),
                                  if (userType == 'cleaner') ...[
                                    SizedBox(width: 8.w),
                                    Container(
                                      padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                                      decoration: BoxDecoration(
                                        color: Color(0xFFE86B2A),
                                        borderRadius: BorderRadius.circular(8.r),
                                      ),
                                      child: Text(
                                        'Cleaner',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 10.sp,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              Row(
                                children: [
                                  Text(
                                    lastMessageTime != null 
                                        ? _formatTimestamp(lastMessageTime)
                                        : '',
                                    style: TextStyle(
                                      fontSize: 12.sp,
                                      color: Colors.grey.shade600,
                                      fontWeight: FontWeight.w400,
                                    ),
                                  ),
                                  if (unreadCount > 0)
                                    SizedBox(width: 8.w),
                                  if (unreadCount > 0)
                                    Container(
                                      padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 2.h),
                                      decoration: BoxDecoration(
                                        color: unreadBadgeColor,
                                        borderRadius: BorderRadius.circular(12.r),
                                      ),
                                      child: Text(
                                        unreadCount.toString(),
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 11.sp,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                          SizedBox(height: 3.h),
                          Text(
                            lastMessage,
                            style: TextStyle(
                              fontSize: 13.sp,
                              color: Colors.grey.shade700,
                              fontWeight: FontWeight.w400,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildEmptyChatState() {
    return Container(); // Empty container - shows nothing
  }

  Widget _buildChatArea() {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('chats')
          .doc(_selectedConversationId)
          .snapshots(),
      builder: (context, chatSnapshot) {
        if (chatSnapshot.hasError) {
          return Center(
            child: Text(
              'Error loading chat: ${chatSnapshot.error}',
              style: TextStyle(color: Colors.red),
            ),
          );
        }

        if (chatSnapshot.connectionState == ConnectionState.waiting) {
          return Center(
            child: CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF28A9BF)),
            ),
          );
        }

        final chatData = chatSnapshot.data?.data() as Map<String, dynamic>?;
        final userName = chatData?['userName'] ?? 'User';
        final isOnline = chatData?['isOnline'] ?? false;

        return Column(
          children: [
            // Chat header
            Container(
              padding: EdgeInsets.all(16.w),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border(
                  bottom: BorderSide(color: Colors.grey.shade300, width: 1),
                ),
              ),
              child: Row(
                children: [
                  Stack(
                    children: [
                      CircleAvatar(
                        radius: 20.r,
                        backgroundColor: Color(0xFF23A6B7),
                        child: Text(
                          userName.isNotEmpty ? userName[0].toUpperCase() : 'U',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 14.sp,
                          ),
                        ),
                      ),
                      if (isOnline)
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: Container(
                            width: 10.w,
                            height: 10.h,
                            decoration: BoxDecoration(
                              color: Colors.green,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 1.5),
                            ),
                          ),
                        ),
                    ],
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          userName,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16.sp,
                            color: Colors.black,
                          ),
                        ),
                        Text(
                          isOnline ? 'Online' : 'Offline',
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: isOnline ? Colors.green : Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.more_vert, color: Colors.grey),
                    onPressed: () {
                      // Show conversation options
                    },
                  ),
                ],
              ),
            ),
            // Messages area
            Expanded(
              child: _buildMessagesList(),
            ),
            // Message input area
            Container(
              padding: EdgeInsets.all(16.w),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border(
                  top: BorderSide(color: Colors.grey.shade300, width: 1),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      decoration: InputDecoration(
                        hintText: 'Type a message...',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(25.r),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(25.r),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(25.r),
                          borderSide: BorderSide(color: Color(0xFF23A6B7)),
                        ),
                        contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
                      ),
                      maxLines: null,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendMessage(),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Container(
                    decoration: BoxDecoration(
                      color: Color(0xFF23A6B7),
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      icon: Icon(Icons.send, color: Colors.white),
                      onPressed: _sendMessage,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildMessagesList() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('chats')
          .doc(_selectedConversationId)
          .collection('messages')
          .orderBy('timestamp', descending: false)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Text(
              'Error loading messages: ${snapshot.error}',
              style: TextStyle(color: Colors.red),
            ),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(
            child: CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF28A9BF)),
            ),
          );
        }

        final messages = snapshot.data?.docs ?? [];

        if (messages.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.chat_bubble_outline, size: 64.w, color: Colors.grey.shade400),
                SizedBox(height: 16.h),
                Text(
                  'No messages yet',
                  style: TextStyle(
                    fontSize: 16.sp,
                    color: Colors.grey.shade600,
                  ),
                ),
                SizedBox(height: 8.h),
                Text(
                  'Start the conversation by sending a message',
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: Colors.grey.shade500,
                  ),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          controller: _scrollController,
          padding: EdgeInsets.all(16.w),
          itemCount: messages.length,
          itemBuilder: (context, index) {
            final messageData = messages[index].data() as Map<String, dynamic>;
            final isAdmin = messageData['senderType'] == 'admin';
            final timestamp = messageData['timestamp'] as Timestamp?;
            final timeString = timestamp != null 
                ? _formatTimestamp(timestamp) 
                : '';

            return Container(
              margin: EdgeInsets.only(bottom: 12.h),
              child: Row(
                mainAxisAlignment: isAdmin ? MainAxisAlignment.end : MainAxisAlignment.start,
                children: [
                  if (!isAdmin) ...[
                    CircleAvatar(
                      radius: 16.r,
                      backgroundColor: Color(0xFF23A6B7),
                      child: Text(
                        (messageData['senderName'] ?? 'User')[0].toUpperCase(),
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 12.sp,
                        ),
                      ),
                    ),
                    SizedBox(width: 8.w),
                  ],
                  Flexible(
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
                      decoration: BoxDecoration(
                        color: isAdmin ? Color(0xFF23A6B7) : Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(20.r),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            messageData['text'] ?? '',
                            style: TextStyle(
                              color: isAdmin ? Colors.white : Colors.black,
                              fontSize: 14.sp,
                            ),
                          ),
                          SizedBox(height: 4.h),
                          Text(
                            timeString,
                            style: TextStyle(
                              color: isAdmin ? Colors.white70 : Colors.grey.shade600,
                              fontSize: 10.sp,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (isAdmin) ...[
                    SizedBox(width: 8.w),
                    CircleAvatar(
                      radius: 16.r,
                      backgroundColor: Color(0xFFE86B2A),
                      child: Icon(Icons.admin_panel_settings, color: Colors.white, size: 16.w),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  String _formatTimestamp(Timestamp timestamp) {
    final now = DateTime.now();
    final messageTime = timestamp.toDate();
    final difference = now.difference(messageTime);

    if (difference.inDays > 0) {
      return '${messageTime.day}/${messageTime.month} ${messageTime.hour}:${messageTime.minute.toString().padLeft(2, '0')}';
    } else if (difference.inHours > 0) {
      return '${difference.inHours}h ago';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes}m ago';
    } else {
      return 'Just now';
    }
  }
}
