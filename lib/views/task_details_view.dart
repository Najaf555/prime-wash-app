import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../widget/custom_time_picker.dart';

class TaskDetailsView extends StatefulWidget {
  final Map<String, dynamic> task;
  final List<Map<String, dynamic>> cleaners;

  const TaskDetailsView({
    super.key,
    required this.task,
    required this.cleaners,
  });

  @override
  State<TaskDetailsView> createState() => _TaskDetailsViewState();
}

class _TaskDetailsViewState extends State<TaskDetailsView> {
  String? selectedCleanerId;
  String? selectedCleanerName;
  Map<String, bool> expansionStates = {}; // Track expansion state for each card
  DateTime? selectedAssignmentDate;
  TimeOfDay? selectedAssignmentTime;
  Map<String, String> taskStatuses = {}; // Track status for each task card
  String? currentAssignmentCardId; // Track which card is currently being assigned
  Map<String, int> cleanerTaskCounts = {}; // Track task count for each cleaner

  @override
  void initState() {
    super.initState();
    _initializeCleanerTaskCounts();
    _loadTaskStatusFromFirestore();
  }

  void _initializeCleanerTaskCounts() async {
    // Load real-time task counts from Firestore instead of relying on passed data
    print('🔄 Loading real-time task counts for cleaners...');
    
    for (var cleaner in widget.cleaners) {
      final cleanerId = cleaner['id'].toString();
      
      // Calculate real task count from Firestore
      final realTaskCount = await _calculateCleanerTaskCount(cleanerId);
      
      cleanerTaskCounts[cleanerId] = realTaskCount;
      print('🔧 Set cleaner $cleanerId to $realTaskCount tasks (from real data)');
    }
    
    // Update UI after loading real counts
    if (mounted) {
      setState(() {});
    }
    
    print('📊 Real-time task counts loaded: $cleanerTaskCounts');
  }

  /// Calculate real task count for a specific cleaner from Firestore
  Future<int> _calculateCleanerTaskCount(String cleanerId) async {
    try {
      int totalTaskCount = 0;

      // Count tasks from subscription sub-collections
      final subscriptionsSnapshot = await FirebaseFirestore.instance
          .collection('subscriptions')
          .get();

      for (var subscriptionDoc in subscriptionsSnapshot.docs) {
        final tasksSnapshot = await FirebaseFirestore.instance
            .collection('subscriptions')
            .doc(subscriptionDoc.id)
            .collection('tasks')
            .where('cleanerId', isEqualTo: cleanerId)
            .where('status', isEqualTo: 'scheduled')
            .get();

        totalTaskCount += tasksSnapshot.docs.length;
      }

      // Count tasks from booking collection (assigned bookings)
      final bookingsSnapshot = await FirebaseFirestore.instance
          .collection('bookings')
          .where('cleaner_id', isEqualTo: cleanerId)
          .where('status', isEqualTo: 'assigned')
          .get();

      totalTaskCount += bookingsSnapshot.docs.length;

      return totalTaskCount;
    } catch (e) {
      print('❌ Error calculating task count for cleaner $cleanerId: $e');
      return 0;
    }
  }

  int _getCleanerTaskCount(String cleanerId) {
    return cleanerTaskCounts[cleanerId] ?? 0;
  }

  void _incrementCleanerTaskCount(String cleanerId) async {
    // Instead of incrementing, recalculate the real count
    try {
      final realCount = await _calculateCleanerTaskCount(cleanerId);
      setState(() {
        cleanerTaskCounts[cleanerId] = realCount;
        print('✅ Updated real task count for cleaner $cleanerId to $realCount');
      });
    } catch (e) {
      print('❌ Error updating task count for cleaner $cleanerId: $e');
      // Fallback to increment if calculation fails
      setState(() {
        cleanerTaskCounts[cleanerId] = (cleanerTaskCounts[cleanerId] ?? 0) + 1;
      });
    }
  }

  String? _getWashDayFromCardId(String? cardId) {
    if (cardId == null || !cardId.contains('_')) return null;
    
    // Extract wash day from cardId format: "taskId_washDay"
    final parts = cardId.split('_');
    if (parts.length >= 2) {
      return parts[1]; // Return the wash day part
    }
    return null;
  }

  Future<void> _loadTaskStatusFromFirestore() async {
    try {
      final taskType = widget.task['taskType']?.toString() ?? 'subscription';
      final taskId = widget.task['id']?.toString();

      if (taskId == null) {
        print('❌ Missing task ID for status loading');
        return;
      }

      final isSubscription = taskType == 'subscription';
      
      if (isSubscription) {
        // For subscription tasks, check individual task sub-collection
        await _loadSubscriptionTaskStatuses(taskId);
      } else {
        // For one-time tasks, check the booking document
        await _loadBookingTaskStatus(taskId);
      }
    } catch (e) {
      print('❌ Error loading task status from Firestore: $e');
    }
  }

  Future<void> _loadSubscriptionTaskStatuses(String subscriptionId) async {
    try {
      // Load all tasks from the sub-collection
      final tasksSnapshot = await FirebaseFirestore.instance
          .collection('subscriptions')
          .doc(subscriptionId)
          .collection('tasks')
          .get();

      if (tasksSnapshot.docs.isNotEmpty) {
        setState(() {
          // Reset all statuses first
          final washDays = widget.task['wash_days'] as List<dynamic>? ?? [];
          for (String washDay in washDays) {
            final cardId = '${widget.task['id']}_$washDay';
            taskStatuses[cardId] = 'pending'; // Reset to pending
          }

          // Update only the specifically assigned tasks
          for (var taskDoc in tasksSnapshot.docs) {
            final taskData = taskDoc.data();
            final taskDay = taskData['day']?.toString(); // e.g., "Mon", "Tue"
            final taskStatus = taskData['status']?.toString() ?? 'scheduled';
            
            // Find the matching wash day and update its status
            for (String washDay in washDays) {
              final dayAbbr = _getDayAbbreviation(washDay);
              if (dayAbbr == taskDay && taskStatus == 'scheduled') {
                final cardId = '${widget.task['id']}_$washDay';
                taskStatuses[cardId] = 'assigned';
                print('✅ Found assigned task for $washDay ($dayAbbr)');
                break;
              }
            }
          }
        });
      }
    } catch (e) {
      print('❌ Error loading subscription task statuses: $e');
    }
  }

  Future<void> _loadBookingTaskStatus(String bookingId) async {
    try {
      final docSnapshot = await FirebaseFirestore.instance
          .collection('bookings')
          .doc(bookingId)
          .get();

      if (docSnapshot.exists) {
        final data = docSnapshot.data() as Map<String, dynamic>;
        final firestoreStatus = data['status']?.toString() ?? 'pending';
        
        if (firestoreStatus == 'assigned') {
          setState(() {
            final cardId = '${widget.task['id']}_0';
            taskStatuses[cardId] = 'assigned';
          });
          print('✅ Loaded assigned status for booking $bookingId');
        }
      }
    } catch (e) {
      print('❌ Error loading booking task status: $e');
    }
  }

  String _getDayAbbreviation(String washDay) {
    // Convert full day names to abbreviations to match Firestore data
    final Map<String, String> dayMap = {
      'Monday': 'Mon', 'Tuesday': 'Tue', 'Wednesday': 'Wed',
      'Thursday': 'Thu', 'Friday': 'Fri', 'Saturday': 'Sat', 'Sunday': 'Sun',
      'Mon': 'Mon', 'Tue': 'Tue', 'Wed': 'Wed',
      'Thu': 'Thu', 'Fri': 'Fri', 'Sat': 'Sat', 'Sun': 'Sun',
    };
    return dayMap[washDay] ?? washDay;
  }

  DateTime _getNextWeekDateForWashDay(String washDay) {
    // Get the start of next week (Monday)
    DateTime now = DateTime.now();
    DateTime nextMonday = now.add(Duration(days: (8 - now.weekday) % 7));
    if (nextMonday.isBefore(now) || nextMonday.isAtSameMomentAs(now)) {
      nextMonday = nextMonday.add(Duration(days: 7));
    }

    // Map wash day names to days from Monday (0 = Monday, 1 = Tuesday, etc.)
    Map<String, int> dayOffset = {
      'Monday': 0, 'Mon': 0,
      'Tuesday': 1, 'Tue': 1,
      'Wednesday': 2, 'Wed': 2,
      'Thursday': 3, 'Thu': 3,
      'Friday': 4, 'Fri': 4,
      'Saturday': 5, 'Sat': 5,
      'Sunday': 6, 'Sun': 6,
    };

    int offset = dayOffset[washDay] ?? 0;
    return nextMonday.add(Duration(days: offset));
  }

  String _formatTaskDate(DateTime date) {
    return DateFormat('d MMM').format(date); // e.g., "1 Sept", "2 Sept"
  }

  @override
  Widget build(BuildContext context) {
    final isSubscription = widget.task['taskType'] == 'subscription';
    final packageName = widget.task['packageName'] ?? 'Unknown Package';
    final status = widget.task['status']?.toString() ?? 'pending';
    final startDate = widget.task['startDate'] ?? widget.task['selectedDate'];
    final timeSlot = _getTimeSlotInfo();
    final location = widget.task['location']?.toString() ?? 'No location';
    final vehicleType = widget.task['vehicleTypeName'] ?? widget.task['vehicleType'] ?? 'N/A';
    final customerName = widget.task['customerName'] ?? 'Unknown Client';
    final washDays = widget.task['wash_days'] as List<dynamic>? ?? [];

    return WillPopScope(
      onWillPop: () async {
        Navigator.pop(context, {
          'updatedTaskCounts': cleanerTaskCounts, // Pass back updated task counts on system back
        });
        return false; // Prevent default back action since we handle it manually
      },
      child: Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: Color(0xFF444750), size: 18.sp),
          onPressed: () => Navigator.pop(context, {
            'updatedTaskCounts': cleanerTaskCounts, // Pass back updated task counts when manually navigating back
          }),
        ),
        title: Text(
          'Task Assignment',
          style: TextStyle(
            color: Color(0xFF444750),
            fontWeight: FontWeight.w500,
            fontSize: 20.sp,
          ),
        ),
        centerTitle: true,
      ),
      backgroundColor: Colors.grey[50],
      body: SingleChildScrollView(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Generate task cards based on wash days for subscriptions
            if (isSubscription && washDays.isNotEmpty) ...[
              ...washDays.asMap().entries.map((entry) {
                int index = entry.key;
                String washDay = entry.value.toString();
                return _buildTaskCard(washDay, index, packageName, status, startDate, timeSlot, location, vehicleType, customerName, isSubscription);
              }),
            ] else ...[
              // Single task card for non-subscription or subscription without wash days
              _buildTaskCard('', 0, packageName, status, startDate, timeSlot, location, vehicleType, customerName, isSubscription),
            ],
            
            SizedBox(height: 16.h),
          ],
        ),
      ),
    ), // End of Scaffold
    ); // End of WillPopScope
  }

  Widget _buildTaskCard(String washDay, int index, String packageName, String status, dynamic startDate, String timeSlot, String location, String vehicleType, String customerName, bool isSubscription) {
    // Create unique identifier for this card
    final cardId = isSubscription && washDay.isNotEmpty ? '${widget.task['id']}_$washDay' : '${widget.task['id']}_$index';
    final isExpanded = expansionStates[cardId] ?? false;
    
    // Get current status for this specific card (use updated status if assigned, otherwise original status)
    final currentStatus = taskStatuses[cardId] ?? status;
    
    // Debug information
    print('🔍 Card ID: $cardId, Original Status: $status, Current Status: $currentStatus');
    print('📊 Task Statuses Map: $taskStatuses');
    
    // Calculate actual calendar date for this wash day
    DateTime actualDate = isSubscription && washDay.isNotEmpty 
        ? _getNextWeekDateForWashDay(washDay)
        : (startDate is Timestamp ? startDate.toDate() : (startDate is DateTime ? startDate : DateTime.now()));
    return Container(
      width: double.infinity,
      margin: EdgeInsets.only(bottom: 12.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          // Header Row
          Container(
            padding: EdgeInsets.all(16.w),
            child: Row(
              children: [
                // Task Type Badge
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: isSubscription ? Colors.purple.withOpacity(0.1) : Colors.orange.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8.r),
                    border: Border.all(
                      color: isSubscription ? Colors.purple.withOpacity(0.3) : Colors.orange.withOpacity(0.3),
                      width: 1,
                    ),
                  ),
                  child: Text(
                    isSubscription ? 'WEEKLY' : 'ONE-TIME',
                    style: TextStyle(
                      fontSize: 8.sp,
                      color: isSubscription ? Colors.purple : Colors.orange,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                SizedBox(width: 8.w),
                
                // Wash Day Badge (only for subscriptions with wash days)
                if (isSubscription && washDay.isNotEmpty) ...[
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                    decoration: BoxDecoration(
                      color: Color(0xFF23A6B7).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8.r),
                      border: Border.all(
                        color: Color(0xFF23A6B7).withOpacity(0.3),
                        width: 1,
                      ),
                    ),
                    child: Text(
                      washDay.toUpperCase(),
                      style: TextStyle(
                        fontSize: 8.sp,
                        color: Color(0xFF23A6B7),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  SizedBox(width: 8.w),
                ],
                
                // Package Name
                Expanded(
                  child: Text(
                    packageName,
                    style: TextStyle(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                  ),
                ),
                
                // Assign Button
                                 Container(
                   height: 32.h,
                   child: ElevatedButton.icon(
                     onPressed: () => _showCleanerAssignmentDialog(cardId: cardId),
                     icon: Icon(Icons.person_add, color: Colors.white, size: 14.w),
                     label: Text(
                       'Assign',
                       style: TextStyle(color: Colors.white, fontSize: 12.sp),
                     ),
                     style: ElevatedButton.styleFrom(
                       backgroundColor: Color(0xFFE86B2A),
                       shape: RoundedRectangleBorder(
                         borderRadius: BorderRadius.circular(6.r),
                       ),
                       padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
                     ),
                   ),
                 ),
                
                SizedBox(width: 8.w),
                
                // Expand/Collapse Button
                GestureDetector(
                  onTap: () {
                    setState(() {
                      expansionStates[cardId] = !isExpanded;
                    });
                  },
                  child: Icon(
                    isExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                    color: Colors.grey[600],
                    size: 24.w,
                  ),
                ),
              ],
            ),
          ),
          
          // Status Row
          Container(
            padding: EdgeInsets.symmetric(horizontal: 16.w),
            child: Row(
                             children: [
                 Icon(
                   Icons.radio_button_checked,
                   color: _getStatusColor(currentStatus),
                   size: 16.w,
                 ),
                 SizedBox(width: 8.w),
                 Container(
                   padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                   decoration: BoxDecoration(
                     color: _getStatusColor(currentStatus).withOpacity(0.1),
                     borderRadius: BorderRadius.circular(12.r),
                   ),
                   child: Text(
                     currentStatus.replaceAll('_', ' ').toUpperCase(),
                     style: TextStyle(
                       fontSize: 10.sp,
                       color: _getStatusColor(currentStatus),
                       fontWeight: FontWeight.bold,
                     ),
                   ),
                 ),
                SizedBox(width: 16.w),
                                 Expanded(
                   child: Text(
                     'Task Date: ${_formatTaskDate(actualDate)}${isSubscription && washDay.isNotEmpty ? ' ($washDay)' : ''}',
                     style: TextStyle(
                       fontSize: 12.sp,
                       color: Colors.grey[600],
                       fontWeight: FontWeight.w500,
                     ),
                   ),
                 ),
              ],
            ),
          ),
          
          // Expandable Details
          if (isExpanded) ...[
            SizedBox(height: 16.h),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 16.w),
              child: Column(
                children: [
                  _buildDetailRow('Service Type:', packageName),
                  _buildDetailRow('Vehicle Type:', vehicleType),
                  _buildDetailRow('Time Slot:', timeSlot),
                  _buildDetailRow('Location:', location),
                  _buildDetailRow('Client:', customerName),
                  if (isSubscription && washDay.isNotEmpty)
                    _buildDetailRow('Wash Day:', washDay),
                ],
              ),
            ),
          ],
          
          SizedBox(height: 16.h),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: EdgeInsets.only(bottom: 8.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100.w,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.sp,
                color: Colors.grey[600],
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 12.sp,
                color: Colors.black87,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }



  void _showCleanerAssignmentDialog({String? cardId}) {
    // Store the current card ID for assignment
    currentAssignmentCardId = cardId;
    
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Dialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16.r),
              ),
              child: Container(
                width: double.maxFinite,
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.8,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Header
                    Container(
                      padding: EdgeInsets.all(20.w),
                      decoration: BoxDecoration(
                        color: Color(0xFFE86B2A),
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(16.r),
                          topRight: Radius.circular(16.r),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.person_add, color: Colors.white, size: 24.w),
                          SizedBox(width: 12.w),
                          Expanded(
                            child: Text(
                              'Assign Cleaner',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 20.sp,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(context),
                            icon: Icon(Icons.close, color: Colors.white, size: 24.w),
                          ),
                        ],
                      ),
                    ),
                    
                    // Content
                    Flexible(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.all(16.w),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Select a cleaner:',
                              style: TextStyle(
                                fontSize: 16.sp,
                                fontWeight: FontWeight.w600,
                                color: Colors.black87,
                              ),
                            ),
                            
                            SizedBox(height: 16.h),
                            
                            // Cleaners List
                            ListView.separated(
                              shrinkWrap: true,
                              physics: NeverScrollableScrollPhysics(),
                              itemCount: widget.cleaners.length,
                              separatorBuilder: (context, index) => SizedBox(height: 12.h),
                              itemBuilder: (context, index) {
                                final cleaner = widget.cleaners[index];
                                final isAvailable = cleaner['isAvailable'] ?? true;
                                final cleanerId = cleaner['id'].toString();
                                final currentTasks = _getCleanerTaskCount(cleanerId); // Use dynamic count
                                final cleanerName = cleaner['name'].toString();
                                final cleanerEmail = cleaner['email'].toString();
                                final isSelected = selectedCleanerId == cleaner['id'];
                                
                                return GestureDetector(
                                  onTap: isAvailable ? () {
                                    setDialogState(() {
                                      // Toggle selection - allow deselection by tapping the same cleaner
                                      if (selectedCleanerId == cleaner['id']) {
                                        selectedCleanerId = null;
                                        selectedCleanerName = null;
                                      } else {
                                        selectedCleanerId = cleaner['id'];
                                        selectedCleanerName = cleaner['name'];
                                        // Open custom time picker immediately when cleaner is selected
                                        Future.delayed(Duration(milliseconds: 100), () {
                                          _showCustomTimePickerDialog(setDialogState, cleaner['id'], cardId: currentAssignmentCardId);
                                        });
                                      }
                                    });
                                  } : null,
                                  child: Container(
                                    padding: EdgeInsets.all(16.w),
                                    decoration: BoxDecoration(
                                      color: isSelected ? Color(0xFFE86B2A).withOpacity(0.1) : Colors.grey[50],
                                      borderRadius: BorderRadius.circular(12.r),
                                      border: Border.all(
                                        color: isSelected ? Color(0xFFE86B2A) : Colors.grey.withOpacity(0.3),
                                        width: isSelected ? 2 : 1,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        // Avatar
                                        CircleAvatar(
                                          radius: 24.r,
                                          backgroundColor: _getCleanerAvatarColor(index),
                                          child: Text(
                                            cleanerName.substring(0, 1).toUpperCase(),
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 18.sp,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                        
                                        SizedBox(width: 16.w),
                                        
                                        // Cleaner Info
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                cleanerName,
                                                style: TextStyle(
                                                  fontSize: 16.sp,
                                                  fontWeight: FontWeight.w600,
                                                  color: Colors.black87,
                                                ),
                                              ),
                                              SizedBox(height: 4.h),
                                              Text(
                                                cleanerEmail,
                                                style: TextStyle(
                                                  fontSize: 12.sp,
                                                  color: Colors.grey[600],
                                                ),
                                              ),
                                              SizedBox(height: 4.h),
                                              Text(
                                                '$currentTasks tasks',
                                                style: TextStyle(
                                                  fontSize: 12.sp,
                                                  color: Colors.grey[600],
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        
                                        // Status Indicator
                                        Container(
                                          width: 24.w,
                                          height: 24.w,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: isAvailable ? Colors.green : Colors.red,
                                          ),
                                          child: Icon(
                                            isAvailable ? Icons.check : Icons.close,
                                            color: Colors.white,
                                            size: 16.w,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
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







  String _formatDate(dynamic date) {
    if (date == null) return 'N/A';
    
    try {
      DateTime dateTime;
      if (date is Timestamp) {
        dateTime = date.toDate();
      } else if (date is DateTime) {
        dateTime = date;
      } else {
        return 'Invalid Date';
      }
      return DateFormat('MMM dd, yyyy').format(dateTime);
    } catch (e) {
      return 'Invalid Date';
    }
  }

  String _getTimeSlotInfo() {
    final cleaningTimeSlot = widget.task['cleaningTimeSlot'];
    if (cleaningTimeSlot != null && cleaningTimeSlot is Map<String, dynamic>) {
      final startTime = cleaningTimeSlot['startTime'];
      final endTime = cleaningTimeSlot['endTime'];
      
      if (startTime != null && endTime != null) {
        return '$startTime - $endTime';
      }
    }
    
    return '9:24 AM - 4:25 PM';
  }



  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return Colors.orange;
      case 'assigned':
        return Colors.blue;
      case 'in_progress':
        return Colors.blue;
      case 'completed':
        return Colors.green;
      case 'cancelled':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  void _assignTask() {
    if (selectedCleanerId != null && selectedCleanerName != null) {
      Navigator.pop(context, {
        'cleanerId': selectedCleanerId,
        'cleanerName': selectedCleanerName,
      });
    }
  }



  void _showCustomTimePickerDialog(StateSetter setDialogState, String cleanerId, {String? cardId}) {
    // Determine if this is a subscription task
    final isSubscription = widget.task['taskType'] == 'subscription';
    final subscriptionId = isSubscription ? widget.task['id'] : null;
    
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return CustomTimePicker(
          initialTime: selectedAssignmentTime,
          subscriptionId: subscriptionId,
          cleanerId: selectedCleanerId,
          cleanerName: selectedCleanerName,
          taskData: widget.task,
          specificWashDay: _getWashDayFromCardId(cardId),
          onAssign: (TimeOfDay selectedTime) {
            setState(() {
              selectedAssignmentTime = selectedTime;
              
              // Update the status to "assigned" for this specific task card
              if (currentAssignmentCardId != null) {
                taskStatuses[currentAssignmentCardId!] = 'assigned';
                print('✅ Updated status for card $currentAssignmentCardId to assigned');
              }
              
              // Increment task count for the selected cleaner
              if (selectedCleanerId != null) {
                _incrementCleanerTaskCount(selectedCleanerId!);
              }
            });
            setDialogState(() {
              selectedAssignmentTime = selectedTime;
              
              // Also update the dialog state to refresh the task count display
              if (selectedCleanerId != null) {
                // This will trigger a rebuild of the dialog with updated task count
              }
            });
            
            // Close cleaner dialog and assign task
            Navigator.pop(context); // Close cleaner dialog
            _assignTaskWithDate(); // Assign the task
          },
          onCancel: () {
            // Just close the time picker, keep cleaner dialog open
            Navigator.pop(context);
          },
        );
      },
    );
  }



  void _assignTaskWithDate() {
    if (selectedCleanerId != null && selectedCleanerName != null) {
      // Convert TimeOfDay to string format
      String? timeString;
      if (selectedAssignmentTime != null) {
        final hour = selectedAssignmentTime!.hourOfPeriod == 0 ? 12 : selectedAssignmentTime!.hourOfPeriod;
        final minute = selectedAssignmentTime!.minute.toString().padLeft(2, '0');
        final period = selectedAssignmentTime!.period == DayPeriod.am ? 'AM' : 'PM';
        timeString = '$hour:$minute $period';
      }
      
      // Show success message and stay on current screen
      _showSuccessMessage();
      
      // Refresh task counts to reflect the new assignment
      _refreshTaskCountsAfterAssignment();
      
      // Reset selection state for next assignment
      setState(() {
        selectedCleanerId = null;
        selectedCleanerName = null;
        selectedAssignmentDate = null;
        selectedAssignmentTime = null;
        currentAssignmentCardId = null;
      });
      
      print('✅ Task assignment completed. Staying on TaskDetailsView screen.');
    }
  }

  /// Refresh task counts after a successful assignment
  Future<void> _refreshTaskCountsAfterAssignment() async {
    try {
      print('🔄 Refreshing task counts after assignment...');
      
      // Recalculate task counts for all cleaners
      for (var cleaner in widget.cleaners) {
        final cleanerId = cleaner['id'].toString();
        final updatedCount = await _calculateCleanerTaskCount(cleanerId);
        cleanerTaskCounts[cleanerId] = updatedCount;
        print('🔄 Updated cleaner $cleanerId count to $updatedCount');
      }
      
      // Update UI
      if (mounted) {
        setState(() {});
      }
      
      print('✅ Task counts refreshed successfully');
    } catch (e) {
      print('❌ Error refreshing task counts: $e');
    }
  }

  void _showSuccessMessage() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(Icons.check_circle, color: Colors.white, size: 20.w),
            SizedBox(width: 12.w),
            Expanded(
              child: Text(
                'Task assigned to $selectedCleanerName successfully!',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: Colors.green,
        duration: Duration(seconds: 3),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8.r),
        ),
      ),
    );
  }

  void _showErrorMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(Icons.error_outline, color: Colors.white, size: 20.w),
            SizedBox(width: 12.w),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: Colors.red,
        duration: Duration(seconds: 3),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8.r),
        ),
      ),
    );
  }

  Color _getCleanerAvatarColor(int index) {
    final colors = [
      Color(0xFFE86B2A), // Orange
      Color(0xFF23A6B7), // Teal
      Color(0xFF8E44AD), // Purple
      Color(0xFF27AE60), // Green
      Color(0xFFF39C12), // Yellow
      Color(0xFFE74C3C), // Red
    ];
    return colors[index % colors.length];
  }
}