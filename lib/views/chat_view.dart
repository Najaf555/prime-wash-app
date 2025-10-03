import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ChatView extends StatefulWidget {
  final String? adminId;
  final String? userId;
  
  const ChatView({
    super.key, 
    this.adminId,
    this.userId,
  });

  @override
  State<ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<ChatView> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _isLoading = true; // Add loading state
  String? _currentChatId;
  String? _currentUserId;
  String? _userName;
  bool _hasAutoScrolled = false; // Flag to prevent multiple auto-scrolls
  
  // Pagination variables (same as subscription_user_view.dart)
  List<DocumentSnapshot> _allMessages = [];
  List<DocumentSnapshot> _displayedMessages = [];
  bool _isLoadingMore = false;
  bool _hasMoreData = true;
  static const int _pageSize = 20;

  @override
  void initState() {
    super.initState();
    _getCurrentUserAndChat();
    
    // Add scroll listener for pagination
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // Scroll listener for pagination (same as subscription_user_view.dart)
  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
      _loadMoreData();
    }
  }

  // Load more data (same as subscription_user_view.dart)
  void _loadMoreData() {
    if (!_isLoadingMore && _hasMoreData) {
      setState(() {
        _isLoadingMore = true;
      });

      // Simulate loading delay
      Future.delayed(Duration(milliseconds: 500), () {
        if (mounted) {
          final currentLength = _displayedMessages.length;
          final nextItems = _allMessages.skip(currentLength).take(_pageSize).toList();
          
          setState(() {
            _displayedMessages.addAll(nextItems);
            _isLoadingMore = false;
            _hasMoreData = _displayedMessages.length < _allMessages.length;
          });
        }
      });
    }
  }

  // Load initial messages (same as subscription_user_view.dart)
  Future<void> _loadMessages() async {
    if (_currentChatId == null) return;

    try {
      setState(() {
        _isLoading = true;
      });

      // Load all messages first (same as subscription view loads all data)
      final query = FirebaseFirestore.instance
          .collection('chats')
          .doc(_currentChatId)
          .collection('messages')
          .orderBy('timestamp', descending: false);

      final snapshot = await query.get();
      
      setState(() {
        _allMessages = snapshot.docs;
        _displayedMessages = _allMessages; // Show all messages initially
        _hasMoreData = false; // No pagination needed when showing all messages
        _isLoading = false;
      });

      print('Loaded ${_allMessages.length} total messages, displaying ${_displayedMessages.length}');
      
      // Auto-scroll to bottom to show the latest message
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients && _displayedMessages.isNotEmpty) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      });
    } catch (e) {
      print('Error loading messages: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  // Refresh messages to get the latest ones (same as subscription_user_view.dart)
  Future<void> _refreshMessages() async {
    if (_currentChatId == null) return;

    try {
      // Load all messages again
      final query = FirebaseFirestore.instance
          .collection('chats')
          .doc(_currentChatId)
          .collection('messages')
          .orderBy('timestamp', descending: false);

      final snapshot = await query.get();
      
      setState(() {
        _allMessages = snapshot.docs;
        // Show all messages when refreshing (not just first page) to ensure latest message is visible
        _displayedMessages = _allMessages;
        _hasMoreData = false; // No more pagination needed when showing all messages
      });

      print('Refreshed messages. Total: ${_allMessages.length}, displaying: ${_displayedMessages.length}');
    } catch (e) {
      print('Error refreshing messages: $e');
    }
  }

  Future<void> _getCurrentUserAndChat() async {
    setState(() {
      _isLoading = true;
    });

    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      setState(() {
        _currentUserId = user.uid;
      });
      
      print('Getting chat for user: ${user.uid}');
      
      // Get user data for display
      try {
        final userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();
        
        if (userDoc.exists) {
          final userData = userDoc.data() as Map<String, dynamic>;
          setState(() {
            _userName = userData['fullName'] ?? 'User';
          });
          print('User name loaded: $_userName');
        }
      } catch (e) {
        print('Error fetching user data: $e');
      }
      
      // Get the most recent chat for this user
      try {
        print('Searching for existing chats...');
        
        // First try to find any chat for this user (without ordering)
        final chatQuery = await FirebaseFirestore.instance
            .collection('chats')
            .where('userId', isEqualTo: user.uid)
            .get();
        
        print('Found ${chatQuery.docs.length} chats for user');
        
        if (chatQuery.docs.isNotEmpty) {
          // Get the most recent chat
          final chatDoc = chatQuery.docs.first;
          final chatData = chatDoc.data();
          print('Existing chat found: ${chatDoc.id}');
          print('Chat data: $chatData');
          
          setState(() {
            _currentChatId = chatDoc.id;
          });
          
          // Load messages for this chat
          await _loadMessages();
        } else {
          print('No existing chat found. Creating a new one...');
          // If no chat exists, create one (this should not happen if message_view.dart worked correctly)
          await _createNewChat(user.uid);
        }
      } catch (e) {
        print('Error fetching chat: $e');
        
        // If there's an error with the query, try to create a new chat
        print('Creating new chat due to error...');
        await _createNewChat(user.uid);
      }
    } else {
      print('No user logged in');
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _createNewChat(String userId) async {
    try {
      print('Creating new chat for user: $userId');
      
      final chatDocRef = await FirebaseFirestore.instance
          .collection('chats')
          .add({
        'userId': userId,
        'userName': _userName ?? 'User',
        'userEmail': FirebaseAuth.instance.currentUser?.email ?? '',
        'createdAt': FieldValue.serverTimestamp(),
        'lastMessage': 'Chat started',
        'lastMessageTime': FieldValue.serverTimestamp(),
        'isActive': true,
        'unreadCount': 0,
        'hasUserResponded': false, // Track if user has sent their first message
      });

      print('Chat document created with ID: ${chatDocRef.id}');

      // Create initial admin message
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

      print('Initial admin message created');

      setState(() {
        _currentChatId = chatDocRef.id;
        _isLoading = false;
      });
      
      print('Chat creation completed. Chat ID: $_currentChatId');
    } catch (e) {
      print('Error creating new chat: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _sendMessage() async {
    if (_messageController.text.trim().isEmpty) return;

    // If no chat ID is available, try to get it again
    if (_currentChatId == null) {
      print('No chat ID found, trying to get chat again...');
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        // Try to find existing chat
        final chatQuery = await FirebaseFirestore.instance
            .collection('chats')
            .where('userId', isEqualTo: user.uid)
            .get();
        
        if (chatQuery.docs.isNotEmpty) {
          setState(() {
            _currentChatId = chatQuery.docs.first.id;
          });
          print('Found existing chat: $_currentChatId');
        } else {
          // Create new chat if none exists
          await _createNewChat(user.uid);
        }
      }
      
      // If still no chat ID, show error
      if (_currentChatId == null) {
        print('Error: Still no chat ID found after retry');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: Chat not found. Please try again.'),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 2),
          ),
        );
        return;
      }
    }

    _sendMessageInternal(_messageController.text.trim());
  }

  void _sendMessageInternal(String messageText) async {
    print('Sending message: $messageText to chat: $_currentChatId');
    
    if (_currentChatId == null) {
      print('Error: No chat ID available');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: Chat not available. Please try again.'),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 3),
        ),
      );
      return;
    }

    // Clear input immediately for better UX
    _messageController.clear();

    try {
      // Add user message to Firestore messages subcollection
      final docRef = await FirebaseFirestore.instance
          .collection('chats')
          .doc(_currentChatId)
          .collection('messages')
          .add({
        'text': messageText,
        'senderType': 'user',
        'senderName': _userName ?? 'User',
        'senderId': _currentUserId,
        'timestamp': FieldValue.serverTimestamp(),
        'isRead': false,
      });

      print('User message saved to Firestore with ID: ${docRef.id}');

      // Update chat document to increment unread count for admin
      await FirebaseFirestore.instance
          .collection('chats')
          .doc(_currentChatId)
          .update({
        'lastMessage': messageText,
        'lastMessageTime': FieldValue.serverTimestamp(),
        'unreadCount': FieldValue.increment(1), // Increment unread count
        'userName': _userName ?? 'User', // Ensure admin sees the user's name
      });

      print('Chat document updated with unread count increment');

      // Refresh messages to show the new message immediately
      await _refreshMessages();
      
      // Scroll to bottom to show the latest message
      _scrollToBottom();

      // Check if this is the user's first message
      final chatDoc = await FirebaseFirestore.instance
          .collection('chats')
          .doc(_currentChatId)
          .get();
      
      final chatData = chatDoc.data() as Map<String, dynamic>?;
      final hasUserResponded = chatData?['hasUserResponded'] ?? false;

      if (!hasUserResponded) {
        // This is the user's first message, replace the initial admin message
        print('First user message detected, replacing initial admin message');
        
        // Get the initial admin message and update it
        final messagesQuery = await FirebaseFirestore.instance
            .collection('chats')
            .doc(_currentChatId)
            .collection('messages')
            .where('senderType', isEqualTo: 'admin')
            .where('text', isEqualTo: 'Hello! How can I help you today?')
            .limit(1)
            .get();
        
        if (messagesQuery.docs.isNotEmpty) {
          // Update the existing admin message
          await FirebaseFirestore.instance
              .collection('chats')
              .doc(_currentChatId)
              .collection('messages')
              .doc(messagesQuery.docs.first.id)
              .update({
            'text': 'Thank you for your message! An admin will respond shortly.',
            'timestamp': FieldValue.serverTimestamp(),
          });
          
          print('Initial admin message updated');
        }
        
        // Update the chat document with all the required fields (only on first message)
        final user = FirebaseAuth.instance.currentUser;
        await FirebaseFirestore.instance
            .collection('chats')
            .doc(_currentChatId)
            .update({
          'createdAt': FieldValue.serverTimestamp(),
          'hasUserResponded': true,
          'isActive': true,
          'lastMessage': 'Thank you for your message! An admin will respond shortly.',
          'lastMessageTime': FieldValue.serverTimestamp(),
          'unreadCount': 1, // Set to 1 for first message
          'userEmail': user?.email ?? '',
          'userId': _currentUserId ?? '',
          'userName': _userName ?? 'User',
        });
        
        print('Chat document updated with first message info');
        
        // Refresh messages again to show the updated admin message
        await _refreshMessages();
        _scrollToBottom();
      }
      
    } catch (e) {
      print('Error sending message: $e');
      
      // Show error message to user
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to send message. Please try again.'),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 3),
        ),
      );
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients && _displayedMessages.isNotEmpty) {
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
      appBar: AppBar(
        backgroundColor: Color(0xFF28A9BF),
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: Colors.white, size: 28.w),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          children: [
            CircleAvatar(
              radius: 18.r,
              backgroundColor: Colors.white,
              child: Icon(
                Icons.admin_panel_settings,
                color: Color(0xFF28A9BF),
                size: 20.w,
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Admin Support',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16.sp,
                    ),
                  ),
                  Text(
                    'Online',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 12.sp,
                    ),
                  ),
                  if (_currentChatId != null)
                    Text(
                      'Chat ID: ${_currentChatId!.substring(0, 8)}...',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 10.sp,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.more_vert, color: Colors.white),
            onPressed: () {
              // Show chat options
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Messages area
          Expanded(
            child: _isLoading
                ? _buildLoadingState()
                : _buildMessagesList(),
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
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(25.r),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: TextField(
                      controller: _messageController,
                      decoration: InputDecoration(
                        hintText: 'Type a message...',
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 16.w,
                          vertical: 12.h,
                        ),
                        // Removed suffixIcon since we no longer need typing indicator
                      ),
                      maxLines: null,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendMessage(),
                      onChanged: (value) {
                        // Removed setState(() { _isTyping = value.isNotEmpty; });
                      },
                    ),
                  ),
                ),
                SizedBox(width: 12.w),
                Container(
                  decoration: BoxDecoration(
                    color: Color(0xFFF16726),
                    shape: BoxShape.circle,
                  ),
                  child: IconButton(
                    icon: Icon(Icons.send, color: Colors.white, size: 20.w),
                    onPressed: _sendMessage,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF28A9BF)),
          ),
          SizedBox(height: 16.h),
          Text(
            'Loading chat...',
            style: TextStyle(
              fontSize: 16.sp,
              color: Colors.grey.shade600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessagesList() {
    print('Building messages list for chat ID: $_currentChatId');
    
    if (_currentChatId == null) {
      print('No chat ID available for messages list');
      return Center(
        child: Text(
          'No chat available',
          style: TextStyle(color: Colors.red),
        ),
      );
    }
    
    if (_isLoading) {
      return _buildLoadingState();
    }

    final messages = _displayedMessages; // Use displayed messages for the list
    print('Retrieved ${messages.length} messages from pagination');

    if (messages.isEmpty) {
      print('No messages found in chat');
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.chat_bubble_outline,
              size: 64.w,
              color: Colors.grey.shade400,
            ),
            SizedBox(height: 16.h),
            Text(
              'No messages yet',
              style: TextStyle(
                fontSize: 16.sp,
                color: Colors.grey.shade600,
                fontWeight: FontWeight.w500,
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              'Start a conversation with our support team',
              style: TextStyle(
                fontSize: 14.sp,
                color: Colors.grey.shade500,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    print('Building ListView with ${messages.length} messages');
    
    return ListView.builder(
      controller: _scrollController,
      padding: EdgeInsets.all(16.w),
      itemCount: messages.length + (_isLoadingMore ? 1 : 0), // +1 for loading indicator
      itemBuilder: (context, index) {
        // Show loading indicator at the bottom when loading more messages
        if (_isLoadingMore && index == messages.length) {
          return Container(
            padding: EdgeInsets.symmetric(vertical: 16.h),
            child: Center(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 16.w,
                    height: 16.h,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF28A9BF)),
                    ),
                  ),
                  SizedBox(width: 8.w),
                  Text(
                    'Loading more messages...',
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ),
          );
        }
        
        // Safety check to prevent RangeError
        if (index >= messages.length) {
          return SizedBox.shrink();
        }
        
        final messageData = messages[index].data() as Map<String, dynamic>;
        final isUser = messageData['senderType'] == 'user';
        final timestamp = messageData['timestamp'] as Timestamp?;
        final timeString = timestamp != null 
            ? _formatTimestamp(timestamp) 
            : '';
        
        print('Message $index: ${messageData['text']} (${messageData['senderType']})');

        return Container(
          margin: EdgeInsets.only(bottom: 12.h),
          child: Row(
            mainAxisAlignment: isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (!isUser) ...[
                CircleAvatar(
                  radius: 16.r,
                  backgroundColor: Color(0xFF28A9BF),
                  child: Icon(
                    Icons.admin_panel_settings,
                    color: Colors.white,
                    size: 16.w,
                  ),
                ),
                SizedBox(width: 8.w),
              ],
              Flexible(
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
                  decoration: BoxDecoration(
                    color: isUser ? Color(0xFFF16726) : Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(20.r),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        messageData['text'] ?? '',
                        style: TextStyle(
                          color: isUser ? Colors.white : Colors.black,
                          fontSize: 14.sp,
                        ),
                      ),
                      SizedBox(height: 4.h),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            timeString,
                            style: TextStyle(
                              color: isUser ? Colors.white70 : Colors.grey.shade600,
                              fontSize: 10.sp,
                            ),
                          ),
                          if (isUser) ...[
                            SizedBox(width: 4.w),
                            Icon(
                              messageData['isRead'] == true
                                  ? Icons.done_all 
                                  : Icons.done,
                              color: messageData['isRead'] == true
                                  ? Colors.blue 
                                  : Colors.white70,
                              size: 12.w,
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (isUser) ...[
                SizedBox(width: 8.w),
                CircleAvatar(
                  radius: 16.r,
                  backgroundColor: Color(0xFF28A9BF),
                  child: Icon(
                    Icons.person,
                    color: Colors.white,
                    size: 16.w,
                  ),
                ),
              ],
            ],
          ),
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
