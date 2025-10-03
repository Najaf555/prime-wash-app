import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'incoming_view.dart';
import '../widget/cleaner_bottom_nav_bar.dart';
import 'cleaner_dashboard_view.dart';
import 'message_view.dart';
import 'inventory_view.dart';
import 'user_profile.dart';

class JobManagementView extends StatefulWidget {
  final bool isAdmin;
  const JobManagementView({super.key, this.isAdmin = false});

  @override
  State<JobManagementView> createState() => _JobManagementViewState();
}

class _JobManagementViewState extends State<JobManagementView> {
  int selectedIndex = 0; // First day of current month selected by default
  String? _currentUserId;
  bool _isLoading = true;
  List<Map<String, dynamic>> _assignedTasks = [];
  Stream<List<Map<String, dynamic>>>? _tasksStream;
  Timer? _periodicTimer;

  // Dynamic calendar variables
  DateTime _currentMonth = DateTime.now();
  List<Map<String, dynamic>> _currentMonthDays = [];
  PageController _pageController = PageController(initialPage: 0);
  
  // Bottom navigation
  int _bottomNavSelectedIndex = 1; // Jobs tab selected (index 1)

  @override
  void initState() {
    super.initState();
    _initializeCalendar();
    _getCurrentUser();
    _startPeriodicRefresh();
  }

  /// Initialize calendar with current month
  void _initializeCalendar() {
    _generateMonthDays(_currentMonth);
    _findTodayIndex();
  }

  /// Generate days for the given month
  void _generateMonthDays(DateTime month) {
    _currentMonthDays.clear();
    
    // Get the last day of the month to find total days
    final lastDay = DateTime(month.year, month.month + 1, 0);
    final totalDays = lastDay.day;
    
    // Generate all days of the month
    for (int day = 1; day <= totalDays; day++) {
      final date = DateTime(month.year, month.month, day);
      final dayName = DateFormat('EEE').format(date); // Mon, Tue, etc.
      
      _currentMonthDays.add({
        'day': dayName,
        'date': day.toString().padLeft(2, '0'), // 01, 02, ..., 31
        'fullDate': date,
        'isToday': _isToday(date),
        'isInCurrentMonth': true,
      });
    }
  }

  /// Check if a date is today
  bool _isToday(DateTime date) {
    final now = DateTime.now();
    return date.year == now.year && 
           date.month == now.month && 
           date.day == now.day;
  }

  /// Find today's index in the current month and set as selected
  void _findTodayIndex() {
    final now = DateTime.now();
    if (now.month == _currentMonth.month && now.year == _currentMonth.year) {
      // If current month, select today
      selectedIndex = now.day - 1; // -1 because array is 0-indexed
    } else {
      // If different month, select first day
      selectedIndex = 0;
    }
  }

  /// Navigate to previous month
  void _goToPreviousMonth() {
    setState(() {
      _currentMonth = DateTime(_currentMonth.year, _currentMonth.month - 1);
      _generateMonthDays(_currentMonth);
      selectedIndex = 0; // Select first day of new month
    });
  }

  /// Navigate to next month  
  void _goToNextMonth() {
    setState(() {
      _currentMonth = DateTime(_currentMonth.year, _currentMonth.month + 1);
      _generateMonthDays(_currentMonth);
      selectedIndex = 0; // Select first day of new month
    });
  }

  @override
  void dispose() {
    _periodicTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  /// Get current cleaner and fetch their assigned tasks
  Future<void> _getCurrentUser() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        print('👤 Current user detected: ${user.uid}');
        setState(() {
          _currentUserId = user.uid;
        });
        await _fetchAssignedTasks();
      } else {
        print('⚠️ No authenticated user found');
      }
    } catch (e) {
      print('❌ Error getting current user: $e');
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  /// Start periodic refresh for real-time updates
  void _startPeriodicRefresh() {
    // Refresh every 3 seconds to catch new assignments quickly
    _periodicTimer = Timer.periodic(Duration(seconds: 3), (timer) {
      if (mounted && _currentUserId != null) {
        _fetchAssignedTasks();
      }
    });
  }

  /// Fetch assigned tasks for the current cleaner
  Future<void> _fetchAssignedTasks() async {
    if (_currentUserId == null) return;

    try {
      print('🔄 Fetching assigned tasks for cleaner: $_currentUserId');
      
      // Query all subscriptions to find tasks assigned to this cleaner
      final subscriptionsSnapshot = await FirebaseFirestore.instance
          .collection('subscriptions')
          .get();

      List<Map<String, dynamic>> allTasks = [];

      for (var subscriptionDoc in subscriptionsSnapshot.docs) {
        final subscriptionData = subscriptionDoc.data();
        final subscriptionId = subscriptionDoc.id;
        
        // Get tasks from the sub-collection for this subscription
        final tasksSnapshot = await FirebaseFirestore.instance
            .collection('subscriptions')
            .doc(subscriptionId)
            .collection('tasks')
            .where('cleanerId', isEqualTo: _currentUserId)
            .where('status', isEqualTo: 'scheduled')
            .get();

        for (var taskDoc in tasksSnapshot.docs) {
          final taskData = taskDoc.data();
          
          // Combine subscription and task data
          allTasks.add({
            'subscriptionId': subscriptionId,
            'taskId': taskDoc.id,
            'subscriptionData': subscriptionData,
            'taskData': taskData,
          });
        }
      }

      // Process tasks individually instead of grouping
      final individualTasks = _processIndividualTasks(allTasks);
      
      // Filter tasks by selected date
      final filteredTasks = _filterTasksBySelectedDate(individualTasks);
      
      setState(() {
        _assignedTasks = filteredTasks;
      });

      print('✅ Found ${_assignedTasks.length} assigned individual tasks for cleaner $_currentUserId');
      for (var task in _assignedTasks) {
        print('   📋 Task: ${task['dayName']} - ${task['formattedTaskDate']}');
      }
      
    } catch (e) {
      print('❌ Error fetching assigned tasks: $e');
    }
  }

  /// Filter tasks by selected calendar date
  List<Map<String, dynamic>> _filterTasksBySelectedDate(List<Map<String, dynamic>> allTasks) {
    if (_currentMonthDays.isEmpty || selectedIndex >= _currentMonthDays.length) {
      return allTasks; // Return all if no valid selection
    }
    
    // Get the selected date from calendar
    final selectedCalendarDate = _currentMonthDays[selectedIndex]['fullDate'] as DateTime;
    final selectedDateOnly = DateTime(selectedCalendarDate.year, selectedCalendarDate.month, selectedCalendarDate.day);
    
    print('🔍 Filtering tasks for selected date: ${DateFormat('yyyy-MM-dd').format(selectedDateOnly)}');
    
    // Filter tasks that match the selected date
    final filteredTasks = allTasks.where((task) {
      final taskDate = task['taskDate'] as DateTime;
      final taskDateOnly = DateTime(taskDate.year, taskDate.month, taskDate.day);
      
      final matches = taskDateOnly == selectedDateOnly;
      if (matches) {
        print('✅ Task matches selected date: ${task['dayName']} - ${task['formattedTaskDate']}');
      }
      return matches;
    }).toList();
    
    print('📅 Found ${filteredTasks.length} tasks for selected date');
    return filteredTasks;
  }

  /// Handle date selection and refresh tasks
  void _onDateSelected(int index) {
    setState(() {
      selectedIndex = index;
    });
    
    // Refresh tasks to show only tasks for selected date
    _fetchAssignedTasks();
    
    final selectedDate = _currentMonthDays[index]['fullDate'] as DateTime;
    print('📅 Selected date: ${DateFormat('EEEE, MMMM d, yyyy').format(selectedDate)}');
  }

  /// Get empty state title based on selected date
  String _getEmptyStateTitle() {
    if (_currentMonthDays.isEmpty || selectedIndex >= _currentMonthDays.length) {
      return 'No assigned tasks';
    }
    
    final selectedDate = _currentMonthDays[selectedIndex]['fullDate'] as DateTime;
    final formattedDate = DateFormat('EEEE, MMMM d').format(selectedDate);
    return 'No tasks for $formattedDate';
  }

    /// Get empty state message based on selected date
  String _getEmptyStateMessage() {
    if (_currentMonthDays.isEmpty || selectedIndex >= _currentMonthDays.length) {
      return 'Tasks assigned by admin will appear here';
    }
    
    final selectedDate = _currentMonthDays[selectedIndex]['fullDate'] as DateTime;
    final now = DateTime.now();
    final isToday = selectedDate.year == now.year && 
                   selectedDate.month == now.month && 
                   selectedDate.day == now.day;
    
    if (isToday) {
      return 'No tasks assigned for today. Try selecting a different date.';
    } else {
          return 'No tasks assigned for this date. Try selecting a different date.';
    }
  }

  /// Get formatted date string for display at top of screen
  String _getSelectedDateString() {
    if (_currentMonthDays.isEmpty || selectedIndex >= _currentMonthDays.length) {
      return DateFormat('MMMM d, yyyy').format(DateTime.now());
    }
    
    final selectedDate = _currentMonthDays[selectedIndex]['fullDate'] as DateTime;
    return DateFormat('MMMM d, yyyy').format(selectedDate);
  }

  /// Get day description for selected date (Today, Tomorrow, or day name)
  String _getSelectedDayDescription() {
    if (_currentMonthDays.isEmpty || selectedIndex >= _currentMonthDays.length) {
      return 'Today';
    }
    
    final selectedDate = _currentMonthDays[selectedIndex]['fullDate'] as DateTime;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final selectedDay = DateTime(selectedDate.year, selectedDate.month, selectedDate.day);
    
    if (selectedDay == today) {
      return 'Today';
    } else if (selectedDay == today.add(Duration(days: 1))) {
      return 'Tomorrow';
    } else if (selectedDay == today.subtract(Duration(days: 1))) {
      return 'Yesterday';
    } else {
      return DateFormat('EEEE').format(selectedDate); // Monday, Tuesday, etc.
    }
  }

  /// Handle bottom navigation bar item taps
  void _navigateToScreen(int index) {
    if (index == _bottomNavSelectedIndex) return; // Already on this screen
    
    Widget? destination;
    
    switch (index) {
      case 0: // Dashboard
        destination = const CleanerDashboardView();
        break;
      case 1: // Jobs - Current screen
        return; // Already on Jobs screen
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

  /// Process tasks individually to create separate cards for each task assignment
  List<Map<String, dynamic>> _processIndividualTasks(List<Map<String, dynamic>> allTasks) {
    List<Map<String, dynamic>> result = [];
    
    // Create individual card for each task (no grouping)
    for (int i = 0; i < allTasks.length; i++) {
      final task = allTasks[i];
      final taskData = task['taskData'];
      final subscriptionData = task['subscriptionData'];
      
      // Extract task details
      final packageName = subscriptionData['packageName'] ?? 'Unknown Package';
      final dayName = taskData['day'] ?? 'Unknown Day';
      
      // Get task date
      DateTime taskDate = DateTime.now();
      if (taskData['date'] != null) {
        final timestamp = taskData['date'] as Timestamp;
        taskDate = timestamp.toDate();
      }
      
      final formattedTaskDate = _formatTaskDate(taskDate);
      
      // Create individual card data
      result.add({
        'taskId': task['taskId'],
        'subscriptionId': task['subscriptionId'],
        'packageName': packageName,
        'dayName': dayName,
        'taskDate': taskDate,
        'formattedTaskDate': formattedTaskDate,
        'status': 'ongoing',
        'cardIndex': i, // Track card index for color assignment
        'taskData': taskData,
        'subscriptionData': subscriptionData,
      });
    }

    // Sort by task date (earliest first)
    result.sort((a, b) => a['taskDate'].compareTo(b['taskDate']));
    
    // Update card indices after sorting for proper color assignment
    for (int i = 0; i < result.length; i++) {
      result[i]['cardIndex'] = i;
    }

    return result;
  }

  /// Format frequency text to show all assigned days
  String _formatAllDaysFrequencyText(List<String> allDayNames, int frequency) {
    if (allDayNames.isEmpty) return '0x Cleaning Per Week';
    
    if (frequency == 1) {
      final shortDay = _getShortDayName(allDayNames[0]);
      return '$shortDay 1x';
    } else {
      // Show all assigned days for multiple assignments (like in screenshot)
      final shortDays = allDayNames.map((day) => _getShortDayName(day)).toList();
      final dayText = shortDays.join(', ');
      return '$dayText ${frequency}x';
    }
  }

  /// Format frequency text like "Sat 1x" or "Mon, Tue 2x"
  String _formatFrequencyText(List<String> dayNames, int frequency) {
    if (dayNames.isEmpty) return '0x Cleaning Per Week';
    
    if (frequency == 1) {
      // Convert day abbreviation to shorter format if needed
      final shortDay = _getShortDayName(dayNames[0]);
      return '$shortDay 1x';
    } else {
      final shortDays = dayNames.map((day) => _getShortDayName(day)).toList();
      final dayText = shortDays.join(', ');
      return '$dayText ${frequency}x';
    }
  }

  /// Convert day names to shorter format
  String _getShortDayName(String dayName) {
    switch (dayName.toLowerCase()) {
      case 'monday':
      case 'mon':
        return 'Mon';
      case 'tuesday':
      case 'tue':
        return 'Tue';
      case 'wednesday':
      case 'wed':
        return 'Wed';
      case 'thursday':
      case 'thu':
        return 'Thu';
      case 'friday':
      case 'fri':
        return 'Fri';
      case 'saturday':
      case 'sat':
        return 'Sat';
      case 'sunday':
      case 'sun':
        return 'Sun';
      default:
        return dayName.length > 3 ? dayName.substring(0, 3) : dayName;
    }
  }

  /// Format time slot for display
  String _formatTimeSlot(dynamic timeSlot) {
    if (timeSlot == null) return 'Evening 9:24 AM to 4:25 PM';
    
    if (timeSlot is String) {
      // If it's already a formatted string, use it
      if (timeSlot.contains('to') || timeSlot.contains('-')) {
        return timeSlot;
      }
      return 'Evening $timeSlot';
    }
    
    if (timeSlot is Map) {
      // If it's a map with startTime and endTime
      final startTime = timeSlot['startTime']?.toString() ?? '9:24 AM';
      final endTime = timeSlot['endTime']?.toString() ?? '4:25 PM';
      return 'Evening $startTime to $endTime';
    }
    
    return 'Evening 9:24 AM to 4:25 PM';
  }

  /// Format task date for display
  String _formatTaskDate(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final taskDay = DateTime(date.year, date.month, date.day);
    
    if (taskDay == today) {
      return 'Today';
    } else if (taskDay == today.add(Duration(days: 1))) {
      return 'Tomorrow';
    } else if (taskDay.isBefore(today.add(Duration(days: 7)))) {
      return DateFormat('EEEE').format(date); // Monday, Tuesday, etc.
    } else {
      return DateFormat('MMM d').format(date); // Jan 15, Feb 3, etc.
    }
  }

  /// Build dynamic task card for individual tasks
  Widget _buildTaskCard(Map<String, dynamic> task, int index) {
    // Use cardIndex from task data for proper color assignment
    final cardIndex = task['cardIndex'] ?? index;
    final dayName = task['dayName'] ?? 'Unknown Day';
    final formattedTaskDate = task['formattedTaskDate'] ?? 'Today';
    final packageName = task['packageName'] ?? 'Unknown Package';
    final status = task['status'] ?? 'ongoing';
    
    // Card colors: First task = Orange, rest = Blue
    final cardColors = [
      Color(0xFFF06627), // Orange for first task
      Color(0xFFDAF6FB), // Light Blue for additional tasks
      Color(0xFFDAF6FB), // Light Blue for additional tasks
      Color(0xFFDAF6FB), // Light Blue for additional tasks
      Color(0xFFDAF6FB), // Light Blue for additional tasks
    ];
    
    final textColors = [
      Colors.white, // Orange card - white text
      Colors.black, // Blue cards - black text
      Colors.black, // Blue cards - black text  
      Colors.black, // Blue cards - black text
      Colors.black, // Blue cards - black text
    ];
    
    final cardColor = cardColors[cardIndex == 0 ? 0 : 1]; // Orange for first, blue for rest
    final textColor = textColors[cardIndex == 0 ? 0 : 1];
    final isOrangeCard = cardIndex == 0; // Only first card is orange
    
    return Padding(
      padding: EdgeInsets.only(bottom: 16.h),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          GestureDetector(
            onTap: () {
              if (isOrangeCard) {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => IncomingView(isAdmin: widget.isAdmin)),
                );
              }
            },
            child: Container(
              width: 280.w,
              height: isOrangeCard ? 190.h : 170.h,
              padding: EdgeInsets.symmetric(
                vertical: isOrangeCard ? 20.h : 28.h, 
                horizontal: 16.w,
              ),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(20.r),
              ),
              child: isOrangeCard ? _buildOrangeCardContent(dayName, formattedTaskDate, textColor) 
                                : _buildRegularCardContent(dayName, formattedTaskDate, textColor, task),
            ),
          ),
        ],
      ),
    );
  }

  /// Build orange card content (first card with special styling)
  Widget _buildOrangeCardContent(String dayName, String formattedTaskDate, Color textColor) {
    return Stack(
      children: [
        // Large faded circle at top right
        Positioned(
          top: -30.h,
          right: -30.w,
          child: Container(
            width: 120.w,
            height: 120.w,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.15),
              shape: BoxShape.circle,
            ),
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '$dayName 1x', // Show day name with frequency
                    style: TextStyle(
                      color: textColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 16.sp,
                    ),
                  ),
                ),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: Color(0xFFFFA726), // Lighter orange
                    borderRadius: BorderRadius.circular(16.r),
                  ),
                  child: Text(
                    'Ongoing',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 12.sp,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 12.h),
            Text(
              formattedTaskDate, // Show only task date, no time slot
              style: TextStyle(
                color: textColor,
                fontSize: 14.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
            Spacer(),
            Row(
              children: [
                _avatarImage('assets/images/user1.png'),
                Transform.translate(
                  offset: Offset(-12.w, 0),
                  child: _avatarImage('assets/images/user2.png'),
                ),
                Transform.translate(
                  offset: Offset(-24.w, 0),
                  child: _avatarImage('assets/images/userimage.png'),
                ),
                Transform.translate(
                  offset: Offset(-36.w, 0),
                  child: _avatarImage('assets/images/User.png'),
                ),
                Transform.translate(
                  offset: Offset(-48.w, 0),
                  child: _avatarImage('assets/images/Saport.png'),
                ),
              ],
            ),
            SizedBox(height: 4.h),
            Text(
              'Cleaning Progress Images',
              style: TextStyle(
                color: textColor,
                fontSize: 10.sp,
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Handle task acceptance
  void _acceptTask(Map<String, dynamic> task) {
    // Navigate to IncomingView with task data
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => IncomingView(
          isAdmin: widget.isAdmin,
          taskData: task, // Pass task data
        ),
      ),
    );
  }

  /// Build regular card content (blue cards for additional tasks)
  Widget _buildRegularCardContent(String dayName, String formattedTaskDate, Color textColor, Map<String, dynamic> task) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '$dayName 1x', // Show day name with frequency
                style: TextStyle(
                  color: textColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 16.sp,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: 8.h),
        Text(
          formattedTaskDate, // Show only task date, no time slot
          style: TextStyle(
            color: textColor,
            fontSize: 14.sp,
            fontWeight: FontWeight.w600,
          ),
        ),
        Spacer(),
        Row(
          children: [
            Expanded(
              child: Text(
                'Incoming Job',
                style: TextStyle(
                  color: textColor,
                  fontSize: 14.sp,
                ),
              ),
            ),
                         Container(
               width: 32.w,
               height: 32.w,
               decoration: BoxDecoration(
                 color: Color(0xFFF06627),
                 borderRadius: BorderRadius.circular(8.r),
               ),
               child: Icon(Icons.close, color: Colors.white, size: 20.sp),
             ),
             SizedBox(width: 8.w),
             GestureDetector(
               onTap: () => _acceptTask(task),
               child: Container(
                 width: 32.w,
                 height: 32.w,
                 decoration: BoxDecoration(
                   color: Color(0xFF23A6B7),
                   borderRadius: BorderRadius.circular(8.r),
                 ),
                 child: Icon(Icons.check, color: Colors.white, size: 20.sp),
               ),
             ),
          ],
        ),
      ],
    );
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
          'Schedule',
          style: TextStyle(
            color: Color(0xFF444750),
            fontWeight: FontWeight.w500,
            fontSize: 24.sp,
          ),
        ),
        centerTitle: true,
      ),
      backgroundColor: Colors.white,
      body: Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
        child: RefreshIndicator(
          onRefresh: _fetchAssignedTasks,
          color: Color(0xFF23A6B7),
            child: SingleChildScrollView(
            physics: AlwaysScrollableScrollPhysics(),
              child: Stack(
                children: [
                  // Blue vertical line as background
                  Positioned(
                    left: (MediaQuery.of(context).size.width - 280.w) / 2 - 40.w, // increased margin between line and cards
                    top: 220.h,
                    child: Column(
                      children: [
                        Container(
                          width: 12.w,
                          height: 12.w,
                          decoration: BoxDecoration(
                            color: Color(0xFF23A6B7),
                            shape: BoxShape.circle,
                          ),
                        ),
                        // Blue vertical line (top half)
                        Container(
                          width: 1.5.w,
                          height: (190.h + 16.h + 170.h) / 2 - 6.w, // half the line minus half the bubble
                          decoration: BoxDecoration(
                            color: Color(0xFF23A6B7),
                            borderRadius: BorderRadius.circular(2.w),
                          ),
                        ),
                        // Outlined blue bubble in the middle
                        Container(
                          width: 16.w,
                          height: 16.w,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(color: Color(0xFF23A6B7), width: 3.w),
                          ),
                        ),
                        // Blue vertical line (bottom half)
                        Container(
                          width: 1.5.w,
                          height: (190.h + 16.h + 170.h) / 2 - 14.w, // half the line minus half the bubble and bottom bubble
                          decoration: BoxDecoration(
                            color: Color(0xFF23A6B7),
                            borderRadius: BorderRadius.circular(2.w),
                          ),
                        ),
                        // Outlined blue bubble at the bottom
                        Container(
                          width: 16.w,
                          height: 16.w,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(color: Color(0xFF23A6B7), width: 3.w),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Foreground: the rest of the scrollable content
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Date and days calendar moved here
                  Text(
                    _getSelectedDateString(),
                    style: TextStyle(
                      fontSize: 24.sp,
                      color: Colors.grey.shade400,
                    ),
                  ),
                  SizedBox(height: 4.h),
                  Text(
                    _getSelectedDayDescription(),
                    style: TextStyle(
                      fontSize: 24.sp,
                      color: Colors.black,
                    ),
                  ),
                  SizedBox(height: 12.h),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8.w),
                    child: SizedBox(
                      height: 120.h, // Increased height for month navigation + calendar
                      child: Column(
                        children: [
                          // Month navigation header
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              IconButton(
                                onPressed: _goToPreviousMonth,
                                icon: Icon(
                                  Icons.chevron_left,
                                  color: Color(0xFF23A6B7),
                                  size: 24.sp,
                                ),
                              ),
                              Text(
                                DateFormat('MMMM yyyy').format(_currentMonth),
                                style: TextStyle(
                                  fontSize: 16.sp,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF444750),
                                ),
                              ),
                              IconButton(
                                onPressed: _goToNextMonth,
                                icon: Icon(
                                  Icons.chevron_right,
                                  color: Color(0xFF23A6B7),
                                  size: 24.sp,
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 8.h),
                          // Scrollable calendar days
                          SizedBox(
                      height: 60.h,
                            child: ListView.builder(
                              scrollDirection: Axis.horizontal,
                              itemCount: _currentMonthDays.length,
                              itemBuilder: (context, index) {
                                final day = _currentMonthDays[index];
                          final isSelected = index == selectedIndex;
                                final isToday = day['isToday'] as bool;
                                
                          return GestureDetector(
                                  onTap: () => _onDateSelected(index),
                            child: Container(
                                    width: 50.w,
                              margin: EdgeInsets.symmetric(horizontal: 4.w),
                              padding: isSelected
                                  ? EdgeInsets.symmetric(horizontal: 6.w, vertical: 4.h)
                                  : EdgeInsets.symmetric(horizontal: 4.w, vertical: 4.h),
                              decoration: isSelected
                                  ? BoxDecoration(
                                      color: Color(0xFF23A6B7),
                                            borderRadius: BorderRadius.circular(4.r),
                                          )
                                        : isToday
                                            ? BoxDecoration(
                                                border: Border.all(color: Color(0xFF23A6B7)),
                                      borderRadius: BorderRadius.circular(4.r),
                                    )
                                  : null,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                          day['day'],
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 10.sp,
                                      color: isSelected
                                          ? Colors.white
                                                : isToday
                                                    ? Color(0xFF23A6B7)
                                          : Colors.grey.shade400,
                                    ),
                                  ),
                                  SizedBox(height: 2.h),
                                  Text(
                                          day['date'],
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 16.sp,
                                            color: isSelected 
                                                ? Colors.white 
                                                : isToday
                                                    ? Color(0xFF23A6B7)
                                                    : Color(0xFF444750),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                              },
                                        ),
                                      ),
                                    ],
                                  ),
                    ),
                  ),
                  // Dynamic task cards
                  SizedBox(height: 28.h),
                  if (_isLoading)
                    Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 40.h),
                        child: CircularProgressIndicator(
                          color: Color(0xFF23A6B7),
                        ),
                      ),
                    )
                  else if (_assignedTasks.isEmpty)
                    Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 40.h),
                        child: Column(
                          children: [
                            Icon(
                              Icons.assignment_outlined,
                              size: 48.sp,
                              color: Colors.grey.shade400,
                            ),
                            SizedBox(height: 16.h),
                            Text(
                              _getEmptyStateTitle(),
                                    style: TextStyle(
                                      fontSize: 16.sp,
                                color: Colors.grey.shade600,
                                fontWeight: FontWeight.w500,
                                    ),
                                  ),
                            SizedBox(height: 8.h),
                            Text(
                              _getEmptyStateMessage(),
                              style: TextStyle(
                                fontSize: 12.sp,
                                color: Colors.grey.shade400,
                        ),
                      ),
                    ],
                  ),
                      ),
                    )
                  else
                    ..._assignedTasks.asMap().entries.map((entry) {
                      final index = entry.key;
                      final task = entry.value;
                      return _buildTaskCard(task, index);
                    }),
                  // ... add more content here
                  SizedBox(height: 100.h), // Add space for bottom nav bar
                ],
              ),
                ],
              ),
            ),
          ),
      ),
      bottomNavigationBar: Container(
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
        child: CleanerBottomNavBar(
          selectedIndex: _bottomNavSelectedIndex,
          onItemTapped: _navigateToScreen,
        ),
      ),
    );
  }


}

// Helper for avatar images
Widget _avatarImage(String asset) {
  return CircleAvatar(
    radius: 12,
    backgroundColor: Colors.white,
    child: CircleAvatar(
      radius: 10,
      backgroundImage: AssetImage(asset),
    ),
  );
}
