import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'task_details_view.dart';

class TaskManagementView extends StatefulWidget {
  const TaskManagementView({super.key});

  @override
  State<TaskManagementView> createState() => _TaskManagementViewState();
}

class _TaskManagementViewState extends State<TaskManagementView> with TickerProviderStateMixin {
  late TabController _tabController;
  bool _isLoading = false;
  List<Map<String, dynamic>> _tasks = [];
  List<Map<String, dynamic>> _cleaners = [];
  
  // Statistics
  int _totalTasks = 0;
  int _pendingTasks = 0;
  int _inProgressTasks = 0;
  int _completedTasks = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _loadTasks();
    _loadCleaners();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadTasks() async {
    setState(() {
      _isLoading = true;
    });

    try {
      print('🔄 Loading tasks from both collections...');
      
      // Fetch from both collections concurrently for better performance
      final futures = await Future.wait([
        _loadBookingTasks(),
        _loadSubscriptionTasks(),
      ]);
      
      final bookingTasks = futures[0];
      final subscriptionTasks = futures[1];
      
      // Combine and sort all tasks by creation date
      final List<Map<String, dynamic>> allTasks = [];
      allTasks.addAll(bookingTasks);
      allTasks.addAll(subscriptionTasks);
      
      // Sort by createdAt in descending order (newest first)
      allTasks.sort((a, b) {
        final aCreatedAt = a['createdAt'];
        final bCreatedAt = b['createdAt'];
        
        if (aCreatedAt == null && bCreatedAt == null) return 0;
        if (aCreatedAt == null) return 1;
        if (bCreatedAt == null) return -1;
        
        // Handle both Timestamp and DateTime
        DateTime aDate, bDate;
        if (aCreatedAt is Timestamp) {
          aDate = aCreatedAt.toDate();
        } else if (aCreatedAt is DateTime) {
          aDate = aCreatedAt;
        } else {
          return 1;
        }
        
        if (bCreatedAt is Timestamp) {
          bDate = bCreatedAt.toDate();
        } else if (bCreatedAt is DateTime) {
          bDate = bCreatedAt;
        } else {
          return -1;
        }
        
        return bDate.compareTo(aDate); // Descending order
      });
      
      // Count by status
      int pending = 0, inProgress = 0, completed = 0, scheduled = 0;
      
      for (var task in allTasks) {
        final status = task['status']?.toString() ?? 'pending';
        switch (status) {
          case 'pending':
            pending++;
            break;
          case 'scheduled':
            scheduled++;
            break;
          case 'assigned':
          case 'in_progress':
            inProgress++;
            break;
          case 'completed':
            completed++;
            break;
        }
      }

      setState(() {
        _totalTasks = allTasks.length;
        _pendingTasks = pending + scheduled; // Group pending and scheduled
        _inProgressTasks = inProgress;
        _completedTasks = completed;
        _tasks = allTasks;
        _isLoading = false;
      });
      
      print('✅ Loaded ${allTasks.length} tasks total');
      print('  - Bookings: ${bookingTasks.length}');
      print('  - Subscriptions: ${subscriptionTasks.length}');
      print('  - Pending/Scheduled: ${pending + scheduled}');
      print('  - In Progress: $inProgress');
      print('  - Completed: $completed');
      
    } catch (e) {
      print('❌ Error loading tasks: $e');
      setState(() {
        _isLoading = false;
      });
      _showSnackBar('Error loading tasks: $e', Colors.red);
    }
  }

  /// Load tasks from bookings collection (one-time services)
  Future<List<Map<String, dynamic>>> _loadBookingTasks() async {
    try {
      print('📋 Loading one-time booking tasks...');
      
      final QuerySnapshot snapshot = await FirebaseFirestore.instance
          .collection('bookings')
          .orderBy('createdAt', descending: true)
          .get();

      final List<Map<String, dynamic>> bookingTasks = [];

      for (var doc in snapshot.docs) {
        try {
          final data = doc.data() as Map<String, dynamic>;
          
          bookingTasks.add({
            'id': doc.id,
            'taskType': 'booking', // Mark as booking task
            'serviceType': 'one_time',
            ...data,
          });
        } catch (e) {
          print('❌ Error processing booking document ${doc.id}: $e');
          // Continue with next document
        }
      }
      
      print('✅ Loaded ${bookingTasks.length} booking tasks');
      return bookingTasks;
      
    } catch (e) {
      print('❌ Error loading booking tasks: $e');
      return [];
    }
  }

  /// Load tasks from subscriptions collection (weekly packages)
  Future<List<Map<String, dynamic>>> _loadSubscriptionTasks() async {
    try {
      print('📦 Loading subscription package tasks...');
      
      final QuerySnapshot snapshot = await FirebaseFirestore.instance
          .collection('subscriptions')
          .orderBy('createdAt', descending: true)
          .get();

      final List<Map<String, dynamic>> subscriptionTasks = [];

      for (var doc in snapshot.docs) {
        try {
          final data = doc.data() as Map<String, dynamic>;
          
          subscriptionTasks.add({
            'id': doc.id,
            'taskType': 'subscription', // Mark as subscription task
            'serviceType': 'subscription',
            ...data,
          });
        } catch (e) {
          print('❌ Error processing subscription document ${doc.id}: $e');
          // Continue with next document
        }
      }
      
      print('✅ Loaded ${subscriptionTasks.length} subscription tasks');
      return subscriptionTasks;
      
    } catch (e) {
      print('❌ Error loading subscription tasks: $e');
      return [];
    }
  }

  Future<void> _loadCleaners() async {
    try {
      print('🔄 Loading cleaners with real-time task counts...');
      
      final QuerySnapshot snapshot = await FirebaseFirestore.instance
          .collection('users')
          .where('userType', isEqualTo: 'Cleaner')
          .get();

      // Initialize cleaners list with fallback to persistent count
      _cleaners = snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        final persistentCount = data['currentTasks'] ?? 0;
        return {
          'id': doc.id,
          'name': data['fullName'] ?? data['firstName'] ?? 'Unknown Cleaner',
          'email': data['email'] ?? 'No email',
          'isAvailable': data['isAvailable'] ?? true,
          'currentTasks': persistentCount, // Use persistent count as fallback
          'taskCountUpdatedAt': data['taskCountUpdatedAt'],
          ...data,
        };
      }).toList();

      // Calculate real task counts for each cleaner from actual task data
      await _calculateRealTaskCounts();
      
      setState(() {
        // Trigger rebuild with updated task counts
      });

      print('✅ Loaded ${_cleaners.length} cleaners with real task counts');
    } catch (e) {
      print('Error loading cleaners: $e');
      _showSnackBar('Error loading cleaners: $e', Colors.red);
    }
  }

  /// Calculate real task counts for each cleaner from Firestore task data
  Future<void> _calculateRealTaskCounts() async {
    try {
      print('🔢 Calculating real task counts for cleaners...');
      
      for (int i = 0; i < _cleaners.length; i++) {
        final cleanerId = _cleaners[i]['id'].toString();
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

        // Update the cleaner's task count
        _cleaners[i]['currentTasks'] = totalTaskCount;
        print('🎯 Cleaner ${_cleaners[i]['name']} has $totalTaskCount assigned tasks');
        
        // Also update the persistent count in Firestore users collection
        try {
          await FirebaseFirestore.instance
              .collection('users')
              .doc(cleanerId)
              .update({
            'currentTasks': totalTaskCount,
            'taskCountUpdatedAt': FieldValue.serverTimestamp(),
          });
          print('✅ Updated persistent task count for ${_cleaners[i]['name']} to $totalTaskCount');
        } catch (e) {
          print('⚠️ Warning: Could not update persistent task count for cleaner $cleanerId: $e');
        }
      }

    } catch (e) {
      print('❌ Error calculating real task counts: $e');
    }
  }

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        duration: Duration(seconds: 3),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8.r),
        ),
      ),
    );
  }

  Color _getStatusColor(dynamic status) {
    final statusStr = status?.toString() ?? 'pending';
    switch (statusStr) {
      case 'pending':
        return Colors.orange;
      case 'assigned':
        return Colors.blue;
      case 'in_progress':
        return Colors.purple;
      case 'completed':
        return Colors.green;
      case 'cancelled':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  Widget _buildStatisticsCard(String title, dynamic value, String subtitle, Color color, IconData icon) {
    return Container(
      padding: EdgeInsets.all(16.w),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: EdgeInsets.all(8.w),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: Icon(icon, color: color, size: 20.w),
              ),
              Spacer(),
              Icon(Icons.trending_up, color: Colors.green, size: 16.w),
            ],
          ),
          SizedBox(height: 12.h),
          Text(
            value,
            style: TextStyle(
              fontSize: 24.sp,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          SizedBox(height: 4.h),
          Text(
            title,
            style: TextStyle(
              fontSize: 14.sp,
              color: Colors.grey[600],
            ),
          ),
          SizedBox(height: 2.h),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 12.sp,
              color: Colors.green,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

    Widget _buildTaskCard(Map<String, dynamic> task) {
    final status = task['status']?.toString() ?? 'pending';
    final isAssignable = status == 'pending' || status == 'assigned' || status == 'scheduled';
    
    return Container(
      margin: EdgeInsets.only(bottom: 12.h),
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
      child: Column(
        children: [
          // Username at the very far left corner
          Container(
            width: double.infinity,
            padding: EdgeInsets.only(left: 16.w, top: 12.h, right: 16.w),
            child: Text(
              _getCustomerDisplayName(task),
              style: TextStyle(
                fontWeight: FontWeight.normal, // Regular font
                fontSize: 10.sp, // Same size as GOLD badge text
                color: Colors.black, // Black color text
              ),
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
              textAlign: TextAlign.left,
            ),
          ),
          // Main card content
          ExpansionTile(
            leading: Container(
              width: 40.w,
              height: 40.w,
              decoration: BoxDecoration(
                color: _getStatusColor(status).withOpacity(0.1),
                borderRadius: BorderRadius.circular(8.r),
              ),
              child: Icon(
                _getTaskIcon(task),
                color: _getStatusColor(status),
                size: 20.w,
              ),
            ),
            title: Row(
              children: [
                // Task type badge
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                  decoration: BoxDecoration(
                    color: _getTaskTypeColor(task).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8.r),
                    border: Border.all(
                      color: _getTaskTypeColor(task).withOpacity(0.3),
                      width: 1,
                    ),
                  ),
                  child: Text(
                    _getTaskTypeLabel(task),
                    style: TextStyle(
                      fontSize: 8.sp,
                      color: _getTaskTypeColor(task),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Spacer(),
                // Package name as gray badge - moved to far right
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: Colors.grey.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: Text(
                    task['packageName'] ?? 'Untitled Task',
                    style: TextStyle(
                      fontSize: 10.sp,
                      color: Colors.grey[600],
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (isAssignable) ...[
                  SizedBox(width: 8.w),
                  // Manage button
                  ElevatedButton.icon(
                    onPressed: () => _navigateToTaskDetails(task),
                    icon: Icon(Icons.person_add, color: Colors.white, size: 14.w),
                    label: Text(
                      'Manage',
                      style: TextStyle(color: Colors.white, fontSize: 12.sp),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Color(0xFFE86B2A),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6.r),
                      ),
                      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
                      minimumSize: Size(80.w, 32.h),
                    ),
                  ),
                ],
              ],
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(height: 4.h),
                // Status and start date row
                Row(
                  children: [
                    // Status badge
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                      decoration: BoxDecoration(
                        color: _getStatusColor(status).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                      child: Text(
                        status.replaceAll('_', ' ').toUpperCase(),
                        style: TextStyle(
                          fontSize: 10.sp,
                          color: _getStatusColor(status),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    SizedBox(width: 12.w),
                    // Start date
                    Expanded(
                      child: Text(
                        'Start: ${_formatShortDate(task['startDate'])}',
                        style: TextStyle(
                          fontSize: 11.sp,
                          color: Colors.grey[600],
                          fontWeight: FontWeight.w500,
                        ),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 8.h),
                // Time slot and location section
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Time slot row
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.access_time,
                          size: 14.w,
                          color: Colors.grey[600],
                        ),
                        SizedBox(width: 4.w),
                        Expanded(
                          child: Text(
                            _getTimeSlotInfo(task),
                            style: TextStyle(
                              fontSize: 10.sp,
                              color: Colors.grey[600],
                              fontWeight: FontWeight.w500,
                            ),
                            softWrap: true,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 4.h),
                    // Location row
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.location_on,
                          size: 14.w,
                          color: Colors.grey[600],
                        ),
                        SizedBox(width: 4.w),
                        Expanded(
                          child: Text(
                            task['location'] ?? 'No location',
                            style: TextStyle(
                              fontSize: 10.sp,
                              color: Colors.grey[600],
                              fontWeight: FontWeight.w500,
                            ),
                            softWrap: true,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                SizedBox(height: 4.h),
              ],
            ),
            children: [
              Padding(
                padding: EdgeInsets.all(16.w),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildInfoRow('Service Type', (task['packageName'] ?? 'N/A').toString()),
                    _buildInfoRow('Vehicle Type', _getVehicleTypeName(task)),
                    _buildInfoRow('Time Slot', _getTimeSlotInfo(task)),
                    _buildInfoRow('Location', (task['location'] ?? 'N/A').toString()),
                    _buildInfoRow('Client', (task['customerName'] ?? 'N/A').toString()),
                    if (task['cleanerName'] != null)
                      _buildInfoRow('Assigned To', task['cleanerName'].toString()),
                    _buildInfoRow('Start Date', _formatStartDate(task['startDate'])),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 4.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100.w,
            child: Text(
              '$label:',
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
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _getCustomerDisplayName(Map<String, dynamic> task) {
    // Try multiple possible field names for customer name
    final customerName = task['customerName'] ?? 
                        task['fullName'] ?? 
                        task['customer_name'] ?? 
                        task['userName'] ?? 
                        task['name'] ?? 
                        'Unknown Client';
    
    return customerName.toString();
  }

  String _formatShortDate(dynamic startDate) {
    if (startDate == null) return 'N/A';
    
    try {
      if (startDate is Timestamp) {
        final date = startDate.toDate();
        return DateFormat('MMM dd, yyyy').format(date);
      } else if (startDate is DateTime) {
        return DateFormat('MMM dd, yyyy').format(startDate);
      }
      return 'Invalid Date';
    } catch (e) {
      return 'Invalid Date';
    }
  }

  String _formatStartDate(dynamic startDate) {
    if (startDate == null) return 'N/A';
    
    try {
      if (startDate is Timestamp) {
        final date = startDate.toDate();
        return DateFormat('MMMM dd, yyyy \'at\' h:mm:ss a \'UTC\'Z').format(date);
      } else if (startDate is DateTime) {
        return DateFormat('MMMM dd, yyyy \'at\' h:mm:ss a \'UTC\'Z').format(startDate);
      }
      return 'Invalid Date';
    } catch (e) {
      return 'Invalid Date';
    }
  }

  String _getVehicleTypeName(Map<String, dynamic> task) {
    // First try to get the actual vehicle type name
    final vehicleTypeName = task['vehicleTypeName'];
    if (vehicleTypeName != null && vehicleTypeName.toString().isNotEmpty) {
      return vehicleTypeName.toString();
    }
    
    // Fallback to vehicle type ID if name is not available
    final vehicleType = task['vehicleType'];
    if (vehicleType != null && vehicleType.toString().isNotEmpty) {
      return vehicleType.toString();
    }
    
    return 'N/A';
  }

  String _getTimeSlotInfo(Map<String, dynamic> task) {
    // Try to get time slot information from cleaningTimeSlot map
    final cleaningTimeSlot = task['cleaningTimeSlot'];
    if (cleaningTimeSlot != null && cleaningTimeSlot is Map<String, dynamic>) {
      final startTime = cleaningTimeSlot['startTime'];
      final endTime = cleaningTimeSlot['endTime'];
      
      if (startTime != null && endTime != null) {
        return '$startTime - $endTime';
      }
    }
    
    // Fallback to selectedTime index if cleaningTimeSlot is not available
    final selectedTime = task['selectedTime'];
    if (selectedTime != null) {
      return 'Time Slot: $selectedTime';
    }
    
    return 'N/A';
  }

  Widget _buildOverviewTab() {
    return SingleChildScrollView(
      padding: EdgeInsets.all(16.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Recent Tasks',
            style: TextStyle(
              fontSize: 18.sp,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          SizedBox(height: 16.h),
          if (_isLoading)
            Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFE86B2A)),
              ),
            )
          else if (_totalTasks == 0)
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.task_alt,
                    size: 64.w,
                    color: Colors.grey[400],
                  ),
                  SizedBox(height: 16.h),
                  Text(
                    'No tasks found',
                    style: TextStyle(
                      fontSize: 18.sp,
                      color: Colors.grey[600],
                    ),
                  ),
                  SizedBox(height: 8.h),
                  Text(
                    'Tasks will appear here when bookings are created',
                    style: TextStyle(
                      fontSize: 14.sp,
                      color: Colors.grey[500],
                    ),
                  ),
                ],
              ),
            )
          else
            ...List.generate(
              _totalTasks > 5 ? 5 : _totalTasks,
              (index) => _buildTaskCard(_tasks[index]),
            ),
        ],
      ),
    );
  }

  Widget _buildFilteredTasksTab(String status) {
    final filteredTasks = _tasks.where((task) => task['status'] == status).toList();
    
    if (filteredTasks.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.task_alt,
              size: 64.w,
              color: Colors.grey[400],
            ),
            SizedBox(height: 16.h),
            Text(
              'No $status tasks',
              style: TextStyle(
                fontSize: 18.sp,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: EdgeInsets.all(16.w),
      itemCount: filteredTasks.length,
      itemBuilder: (context, index) {
        return _buildTaskCard(filteredTasks[index]);
      },
    );
  }

  void _navigateToTaskDetails(Map<String, dynamic> task) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => TaskDetailsView(
          task: task,
          cleaners: _cleaners,
        ),
      ),
    );

    // Handle the result
    if (result != null && result is Map<String, dynamic>) {
      final cleanerId = result['cleanerId'];
      final cleanerName = result['cleanerName'];
      final assignmentDate = result['assignmentDate'] as DateTime?;
      final assignmentTime = result['assignmentTime'] as String?;
      final updatedTaskCounts = result['updatedTaskCounts'] as Map<String, int>?;
      
      // Handle task assignment if cleaner was assigned
      if (cleanerId != null && cleanerName != null) {
        _assignTaskToCleaner(task['id'], cleanerId, cleanerName, assignmentDate: assignmentDate, assignmentTime: assignmentTime);
      }
      
      // Always update cleaner task counts (even if no assignment was made this time)
      if (updatedTaskCounts != null) {
        _updateCleanerTaskCounts(updatedTaskCounts);
      }
    }
  }

  void _updateCleanerTaskCounts(Map<String, int> updatedTaskCounts) async {
    // Instead of just updating local state, recalculate from real data
    print('🔄 Refreshing cleaner task counts with real-time calculation...');
    await _calculateRealTaskCounts();
    setState(() {
      // Trigger rebuild with updated task counts
    });
  }

  void _showAssignmentDialog(Map<String, dynamic> task) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return TaskAssignmentDialog(
          task: task,
          cleaners: _cleaners,
          onAssign: (cleanerId, cleanerName) {
            _assignTaskToCleaner(task['id'], cleanerId, cleanerName);
            Navigator.of(context).pop();
          },
        );
      },
    );
  }

  Future<void> _assignTaskToCleaner(String taskId, String cleanerId, String cleanerName, {DateTime? assignmentDate, String? assignmentTime}) async {
    try {
      print('🔄 Assigning task $taskId to cleaner $cleanerName${assignmentDate != null ? ' for ${DateFormat('MMM dd, yyyy').format(assignmentDate)}' : ''}${assignmentTime != null ? ' at $assignmentTime' : ''}');
      
      // First, determine the task type by checking which collection it belongs to
      DocumentSnapshot? taskDoc;
      String taskCollection = '';
      Map<String, dynamic>? taskData;
      
      // Try bookings collection first (one-time services)
      print('🔍 Checking bookings collection...');
      taskDoc = await FirebaseFirestore.instance
          .collection('bookings')
          .doc(taskId)
          .get();
      
      if (taskDoc.exists) {
        taskCollection = 'bookings';
        taskData = taskDoc.data() as Map<String, dynamic>;
        print('✅ Found task in bookings collection');
      } else {
        // Try subscriptions collection (weekly packages)
        print('🔍 Checking subscriptions collection...');
        taskDoc = await FirebaseFirestore.instance
            .collection('subscriptions')
            .doc(taskId)
            .get();
        
        if (taskDoc.exists) {
          taskCollection = 'subscriptions';
          taskData = taskDoc.data() as Map<String, dynamic>;
          print('✅ Found task in subscriptions collection');
        }
      }
      
      if (taskData == null) {
        print('❌ Task not found in any collection!');
        _showSnackBar('Task not found!', Colors.red);
        return;
      }
      
      print('📋 Task data: ${taskData.keys}');
      
      // Extract task information
      final subscriptionId = taskData['subscriptionId'] as String?;
      final washDays = taskData['wash_days'] as List<dynamic>?;
      final startDate = taskData['startDate'];
      final isSubscriptionTask = taskCollection == 'subscriptions';
      
      print('🔍 Task analysis:');
      print('  - Collection: $taskCollection');
      print('  - Subscription ID: $subscriptionId');
      print('  - Wash Days: $washDays');
      print('  - Is Subscription Task: $isSubscriptionTask');
      
      // Update the main document in the appropriate collection
      await FirebaseFirestore.instance
          .collection(taskCollection)
          .doc(taskId)
          .update({
        'cleaner_id': cleanerId,
        'cleanerName': cleanerName,
        'status': 'assigned',
        'assignedAt': FieldValue.serverTimestamp(),
        'assignmentDate': assignmentDate != null ? Timestamp.fromDate(assignmentDate) : null,
        'assignmentTime': assignmentTime,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      print('✅ Updated $taskCollection document');

      // If this is a subscription task, create daily tasks in the tasks sub-collection
      if (isSubscriptionTask && washDays != null && washDays.isNotEmpty) {
        print('🔄 Creating daily tasks for subscription...');
        await _createDailyTasks(taskId, cleanerId, washDays, startDate, taskData);
      } else if (taskData['subscriptionId'] != null && washDays != null && washDays.isNotEmpty) {
        // Handle booking tasks that reference a subscription
        print('🔄 Creating daily tasks for booking-referenced subscription...');
        await _createDailyTasks(subscriptionId!, cleanerId, washDays, startDate, taskData);
      } else {
        print('ℹ️ No daily tasks created (one-time service or missing wash days)');
      }

      // Create location assignment record for cleaner's location view
      await _createLocationAssignment(cleanerId, cleanerName, taskData);

      // Refresh cleaners with real-time task count calculation
      await _loadCleaners();

      _showSnackBar('Task assigned to $cleanerName${assignmentDate != null ? ' for ${DateFormat('MMM dd, yyyy').format(assignmentDate)}' : ''}${assignmentTime != null ? ' at $assignmentTime' : ''} successfully!', Colors.green);
      _loadTasks();
    } catch (e) {
      print('Error assigning task: $e');
      _showSnackBar('Error assigning task: $e', Colors.red);
    }
  }

  Future<void> _createDailyTasks(String subscriptionId, String cleanerId, List<dynamic> washDays, dynamic startDate, Map<String, dynamic> taskData) async {
    try {
      print('Creating single task for subscription: $subscriptionId');
      print('Wash days: $washDays');
      
      // Convert startDate to DateTime
      DateTime baseDate;
      if (startDate is Timestamp) {
        baseDate = startDate.toDate();
      } else if (startDate is DateTime) {
        baseDate = startDate;
      } else {
        baseDate = DateTime.now();
      }
      
      // Create tasks collection reference
      final tasksCollection = FirebaseFirestore.instance
          .collection('subscriptions')
          .doc(subscriptionId)
          .collection('tasks');
      
      // Find the next wash day from the start date
      DateTime nextWashDate = baseDate;
      String nextWashDay = '';
      
      // Look for the next available wash day (within the next 7 days)
      for (int i = 0; i < 7; i++) {
        final checkDate = baseDate.add(Duration(days: i));
        final dayName = _getDayName(checkDate.weekday);
        
        if (washDays.contains(dayName)) {
          nextWashDate = checkDate;
          nextWashDay = dayName;
          break;
        }
      }
      
      // If no wash day found in the next 7 days, use the first wash day
      if (nextWashDay.isEmpty && washDays.isNotEmpty) {
        nextWashDay = washDays.first;
        // Find the next occurrence of this day
        for (int i = 0; i < 7; i++) {
          final checkDate = baseDate.add(Duration(days: i));
          final dayName = _getDayName(checkDate.weekday);
          
          if (dayName == nextWashDay) {
            nextWashDate = checkDate;
            break;
          }
        }
      }
      
      // Create single task document
      final taskDoc = tasksCollection.doc();
      
      await taskDoc.set({
        'taskId': taskDoc.id,
        'date': Timestamp.fromDate(DateTime(nextWashDate.year, nextWashDate.month, nextWashDate.day, 9, 0)), // 9:00 AM
        'day': nextWashDay,
        'status': 'scheduled',
        'rescheduledTo': null,
        'cleanerId': cleanerId,
        'assignedAt': FieldValue.serverTimestamp(),
        'completedAt': null,
        'pre_condition_img': [],
        'post_condition_img': [],
        'notes': '',
      });
      
      print('✅ Created single task for $nextWashDay, ${nextWashDate.day}/${nextWashDate.month}/${nextWashDate.year}');
      print('✅ Task created successfully for subscription: $subscriptionId');
      
    } catch (e) {
      print('❌ Error creating task: $e');
      throw e;
    }
  }
  
  String _getDayName(int weekday) {
    switch (weekday) {
      case DateTime.monday: return 'Mon';
      case DateTime.tuesday: return 'Tue';
      case DateTime.wednesday: return 'Wed';
      case DateTime.thursday: return 'Thu';
      case DateTime.friday: return 'Fri';
      case DateTime.saturday: return 'Sat';
      case DateTime.sunday: return 'Sun';
      default: return 'Mon';
    }
  }

  /// Get appropriate icon based on task type
  IconData _getTaskIcon(Map<String, dynamic> task) {
    final taskType = task['taskType']?.toString();
    final serviceType = task['serviceType']?.toString();
    
    if (taskType == 'subscription' || serviceType == 'subscription') {
      return Icons.repeat; // Recurring subscription icon
    } else {
      return Icons.cleaning_services; // One-time service icon
    }
  }

  /// Get task type label for display
  String _getTaskTypeLabel(Map<String, dynamic> task) {
    final taskType = task['taskType']?.toString();
    final serviceType = task['serviceType']?.toString();
    
    if (taskType == 'subscription' || serviceType == 'subscription') {
      return 'WEEKLY';
    } else {
      return 'ONE-TIME';
    }
  }

  /// Get task type color for display
  Color _getTaskTypeColor(Map<String, dynamic> task) {
    final taskType = task['taskType']?.toString();
    final serviceType = task['serviceType']?.toString();
    
    if (taskType == 'subscription' || serviceType == 'subscription') {
      return Colors.purple; // Purple for subscription/weekly
    } else {
      return Colors.blue; // Blue for one-time
    }
  }

  Future<void> _createLocationAssignment(String cleanerId, String cleanerName, Map<String, dynamic> taskData) async {
    try {
      print('Creating location assignment for cleaner: $cleanerName');
      
      // Extract location data from task
      final locationData = taskData['locationData'] as Map<String, dynamic>?;
      final location = taskData['location'] as String?;
      
      if (locationData != null) {
        final locationId = locationData['locationId'] as String?;
        final locationName = locationData['locationName'] as String?;
        final address = locationData['address'] as String?;
        
        if (locationId != null && locationName != null) {
          // Check if location assignment already exists for this cleaner and location
          final existingAssignment = await FirebaseFirestore.instance
              .collection('location_assignments')
              .where('cleaner_id', isEqualTo: cleanerId)
              .where('location_id', isEqualTo: locationId)
              .where('is_active', isEqualTo: true)
              .get();
          
          if (existingAssignment.docs.isEmpty) {
            // Create new location assignment
            final assignmentRef = FirebaseFirestore.instance.collection('location_assignments').doc();
            
            await assignmentRef.set({
              'assignment_id': assignmentRef.id,
              'cleaner_id': cleanerId,
              'cleaner_name': cleanerName,
              'location_id': locationId,
              'location_name': locationName,
              'location_address': address ?? '',
              'is_active': true,
              'assigned_at': FieldValue.serverTimestamp(),
              'created_at': FieldValue.serverTimestamp(),
              'updated_at': FieldValue.serverTimestamp(),
            });
            
            print('✅ Location assignment created: $locationName -> $cleanerName');
          } else {
            print('✅ Location assignment already exists: $locationName -> $cleanerName');
          }
        }
      } else if (location != null) {
        // Fallback: use simple location string if locationData is not available
        // Check if location assignment already exists
        final existingAssignment = await FirebaseFirestore.instance
            .collection('location_assignments')
            .where('cleaner_id', isEqualTo: cleanerId)
            .where('location_name', isEqualTo: location)
            .where('is_active', isEqualTo: true)
            .get();
        
        if (existingAssignment.docs.isEmpty) {
          // Create new location assignment with basic location info
          final assignmentRef = FirebaseFirestore.instance.collection('location_assignments').doc();
          
          await assignmentRef.set({
            'assignment_id': assignmentRef.id,
            'cleaner_id': cleanerId,
            'cleaner_name': cleanerName,
            'location_id': 'unknown',
            'location_name': location,
            'location_address': '',
            'is_active': true,
            'assigned_at': FieldValue.serverTimestamp(),
            'created_at': FieldValue.serverTimestamp(),
            'updated_at': FieldValue.serverTimestamp(),
          });
          
          print('✅ Basic location assignment created: $location -> $cleanerName');
        } else {
          print('✅ Basic location assignment already exists: $location -> $cleanerName');
        }
      }
      
    } catch (e) {
      print('❌ Error creating location assignment: $e');
      // Don't throw error as this is a secondary operation
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: Color(0xFFE86B2A)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Task Management',
          style: TextStyle(
            color: Colors.black87,
            fontSize: 20.sp,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            onPressed: () {
              _loadTasks();
              _loadCleaners();
            },
            icon: Icon(Icons.refresh, color: Color(0xFFE86B2A)),
            tooltip: 'Refresh data',
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: Color(0xFFE86B2A),
          unselectedLabelColor: Colors.grey[600],
          indicatorColor: Color(0xFFE86B2A),
          tabs: [
            Tab(text: 'Overview'),
            Tab(text: 'Pending'),
            Tab(text: 'In Progress'),
            Tab(text: 'Completed'),
          ],
        ),
      ),
      body: Column(
        children: [
          // Statistics Section
          Container(
            padding: EdgeInsets.all(16.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Task Overview',
                  style: TextStyle(
                    fontSize: 18.sp,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                SizedBox(height: 16.h),
                Row(
                  children: [
                    Expanded(
                      child: _buildStatisticsCard(
                        'Total Tasks',
                        '$_totalTasks',
                        'All time',
                        Color(0xFF23A6B7),
                        Icons.task_alt,
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: _buildStatisticsCard(
                        'Pending',
                        '$_pendingTasks',
                        'Awaiting assignment',
                        Colors.orange,
                        Icons.schedule,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 12.h),
                Row(
                  children: [
                    Expanded(
                      child: _buildStatisticsCard(
                        'In Progress',
                        '$_inProgressTasks',
                        'Currently working',
                        Colors.purple,
                        Icons.work,
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: _buildStatisticsCard(
                        'Completed',
                        '$_completedTasks',
                        'Successfully done',
                        Colors.green,
                        Icons.check_circle,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          
          // Tab Content
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                // Overview Tab
                _buildOverviewTab(),
                
                // Pending Tab
                _buildFilteredTasksTab('pending'),
                
                // In Progress Tab
                _buildFilteredTasksTab('in_progress'),
                
                // Completed Tab
                _buildFilteredTasksTab('completed'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// Task Assignment Dialog
class TaskAssignmentDialog extends StatefulWidget {
  final Map<String, dynamic> task;
  final List<Map<String, dynamic>> cleaners;
  final Function(String, String) onAssign;

  const TaskAssignmentDialog({
    super.key,
    required this.task,
    required this.cleaners,
    required this.onAssign,
  });

  @override
  State<TaskAssignmentDialog> createState() => _TaskAssignmentDialogState();
}

class _TaskAssignmentDialogState extends State<TaskAssignmentDialog> {
  String? _selectedCleanerId;
  String _searchQuery = '';
  List<Map<String, dynamic>> _filteredCleaners = [];

  @override
  void initState() {
    super.initState();
    _filteredCleaners = widget.cleaners;
  }

  void _filterCleaners(String query) {
    setState(() {
      _searchQuery = query;
      if (query.isEmpty) {
        _filteredCleaners = widget.cleaners;
      } else {
        _filteredCleaners = widget.cleaners.where((cleaner) {
          final name = cleaner['name'].toString().toLowerCase();
          final email = cleaner['email'].toString().toLowerCase();
          final queryLower = query.toLowerCase();
          return name.contains(queryLower) || email.contains(queryLower);
        }).toList();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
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
                      'Assign Task: ${widget.task['packageName'] ?? 'Unknown Task'}',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18.sp,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close, color: Colors.white),
                  ),
                ],
              ),
            ),
            
            // Search Bar
            Padding(
              padding: EdgeInsets.all(16.w),
              child: TextField(
                onChanged: _filterCleaners,
                decoration: InputDecoration(
                  hintText: 'Search cleaners by name or email...',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                ),
              ),
            ),
            
            // Cleaners List
            Flexible(
              child: _filteredCleaners.isEmpty
                  ? Center(
                      child: Padding(
                        padding: EdgeInsets.all(32.w),
                        child: Column(
                          children: [
                            Icon(Icons.search_off, size: 64.w, color: Colors.grey[400]),
                            SizedBox(height: 16.h),
                            Text(
                              'No cleaners found',
                              style: TextStyle(
                                fontSize: 18.sp,
                                color: Colors.grey[600],
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: EdgeInsets.symmetric(horizontal: 16.w),
                      itemCount: _filteredCleaners.length,
                      itemBuilder: (context, index) {
                        final cleaner = _filteredCleaners[index];
                        final isSelected = _selectedCleanerId == cleaner['id'];
                        
                        return Container(
                          margin: EdgeInsets.only(bottom: 8.h),
                          decoration: BoxDecoration(
                            color: isSelected ? Color(0xFFE86B2A).withOpacity(0.1) : Colors.white,
                            borderRadius: BorderRadius.circular(8.r),
                            border: Border.all(
                              color: isSelected ? Color(0xFFE86B2A) : Colors.grey[300]!,
                              width: isSelected ? 2 : 1,
                            ),
                          ),
                          child: ListTile(
                            contentPadding: EdgeInsets.all(12.w),
                            leading: CircleAvatar(
                              backgroundColor: cleaner['isAvailable'] ? Colors.green : Colors.red,
                              child: Icon(
                                Icons.person,
                                color: Colors.white,
                                size: 20.w,
                              ),
                            ),
                            title: Text(
                              cleaner['name'],
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16.sp,
                                color: isSelected ? Color(0xFFE86B2A) : Colors.black87,
                              ),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(height: 4.h),
                                Text(
                                  cleaner['email'],
                                  style: TextStyle(fontSize: 14.sp),
                                ),
                                SizedBox(height: 4.h),
                                Row(
                                  children: [
                                    Container(
                                      padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                                      decoration: BoxDecoration(
                                        color: cleaner['isAvailable'] ? Colors.green.withOpacity(0.1) : Colors.red.withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(8.r),
                                      ),
                                                                              child: Text(
                                          cleaner['isAvailable'] ? 'Available' : 'Busy',
                                          style: TextStyle(
                                            fontSize: 10.sp,
                                            color: cleaner['isAvailable'] ? Colors.green : Colors.red,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                    ),
                                    SizedBox(width: 8.w),
                                    Container(
                                      padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                                      decoration: BoxDecoration(
                                        color: Colors.blue.withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(8.r),
                                      ),
                                      child: Text(
                                        '${cleaner['currentTasks']} tasks',
                                        style: TextStyle(
                                          fontSize: 10.sp,
                                          color: Colors.blue,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            trailing: isSelected
                                ? Icon(Icons.check_circle, color: Color(0xFFE86B2A), size: 24.w)
                                : null,
                            onTap: () {
                              setState(() {
                                _selectedCleanerId = cleaner['id'];
                              });
                            },
                          ),
                        );
                      },
                    ),
            ),
            
            // Action Buttons
            Padding(
              padding: EdgeInsets.all(16.w),
              child: Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text('Cancel'),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _selectedCleanerId == null
                          ? null
                          : () {
                              final cleaner = _filteredCleaners.firstWhere(
                                (c) => c['id'] == _selectedCleanerId,
                              );
                              widget.onAssign(_selectedCleanerId!, cleaner['name']);
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Color(0xFFE86B2A),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                      ),
                      child: Text(
                        'Assign Task',
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
