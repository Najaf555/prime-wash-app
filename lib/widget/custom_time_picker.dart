import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

class CustomTimePicker extends StatefulWidget {
  final TimeOfDay? initialTime;
  final void Function(TimeOfDay selectedTime)? onAssign;
  final VoidCallback? onCancel;
  final String? subscriptionId;
  final String? cleanerId;
  final String? cleanerName;
  final Map<String, dynamic>? taskData;
  final String? specificWashDay;

  const CustomTimePicker({
    super.key,
    this.initialTime,
    this.onAssign,
    this.onCancel,
    this.subscriptionId,
    this.cleanerId,
    this.cleanerName,
    this.taskData,
    this.specificWashDay,
  });

  @override
  State<CustomTimePicker> createState() => _CustomTimePickerState();
}

class _CustomTimePickerState extends State<CustomTimePicker> {
  TimeOfDay? _selectedTime;

  @override
  void initState() {
    super.initState();
    _selectedTime = widget.initialTime;
    // Automatically open the native time picker when widget loads
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _openTimePicker();
    });
  }

  String _formatTimeOfDay(TimeOfDay time) {
    final hour = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.period == DayPeriod.am ? 'AM' : 'PM';
    return '$hour:$minute $period';
  }

  Future<void> _openTimePicker() async {
    final TimeOfDay? pickedTime = await showTimePicker(
      context: context,
      initialTime: _selectedTime ?? TimeOfDay.now(),
      builder: (BuildContext context, Widget? child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: Color(0xFFE86B2A), // Orange theme
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: Colors.black,
            ),
            timePickerTheme: TimePickerThemeData(
              backgroundColor: Colors.white,
              hourMinuteTextColor: Colors.black,
              dayPeriodTextColor: Colors.black,
              dialHandColor: Color(0xFFE86B2A),
              dialTextColor: Colors.black,
            ),
          ),
          child: child!,
        );
      },
    );

    if (pickedTime != null) {
      setState(() {
        _selectedTime = pickedTime;
      });
    }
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

  String _getCurrentWashDay() {
    // Use the specific wash day passed from the task details view
    if (widget.specificWashDay != null && widget.specificWashDay!.isNotEmpty) {
      return widget.specificWashDay!;
    }
    
    // Fallback: Get the wash day from task data
    final taskData = widget.taskData;
    if (taskData != null) {
      final washDays = taskData['wash_days'] as List<dynamic>? ?? [];
      if (washDays.isNotEmpty) {
        return washDays[0].toString();
      }
    }
    
    // Final fallback to current day if no wash day found
    return DateFormat('EEEE').format(DateTime.now());
  }

  Future<void> _updateBookingStatusIfNeeded(DateTime taskDate) async {
    try {
      final taskData = widget.taskData;
      if (taskData == null) return;

      final taskType = taskData['taskType']?.toString() ?? 'subscription';
      
      // Only update parent status for one-time bookings, not subscriptions
      if (taskType != 'subscription') {
        final taskId = taskData['id']?.toString();
        if (taskId != null) {
          await FirebaseFirestore.instance
              .collection('bookings')
              .doc(taskId)
              .update({
            'status': 'assigned',
            'assignedAt': FieldValue.serverTimestamp(),
            'cleaner_id': widget.cleanerId,
            'cleanerName': widget.cleanerName,
            'taskDate': Timestamp.fromDate(taskDate),
            'updatedAt': FieldValue.serverTimestamp(),
          });
          print('✅ Updated booking status to assigned');
        }
      }
      // For subscriptions, we only track individual tasks in sub-collection
    } catch (e) {
      print('❌ Error updating booking status: $e');
    }
  }



  Future<void> _createTaskSubCollection() async {
    if (widget.subscriptionId == null || widget.cleanerId == null || _selectedTime == null) {
      print('❌ Missing required data for task creation');
      return;
    }

    try {
      // Generate a unique task ID
      final taskRef = FirebaseFirestore.instance
          .collection('subscriptions')
          .doc(widget.subscriptionId)
          .collection('tasks')
          .doc();

      final taskId = taskRef.id;

      // Get the wash day and calculate the correct task date
      final washDay = _getCurrentWashDay();
      final taskDate = _getNextWeekDateForWashDay(washDay);
      
      // Create the date timestamp with selected time on the correct date
      final selectedDateTime = DateTime(
        taskDate.year,
        taskDate.month,
        taskDate.day,
        _selectedTime!.hour,
        _selectedTime!.minute,
      );

      // Get day abbreviation from the calculated date
      final dayAbbreviation = DateFormat('E').format(selectedDateTime);

      // Create task data
      final taskData = {
        'assignedAt': FieldValue.serverTimestamp(),
        'cleanerId': widget.cleanerId,
        'completedAt': null,
        'date': Timestamp.fromDate(selectedDateTime),
        'day': dayAbbreviation,
        'notes': '',
        'post_condition_img': [],
        'pre_condition_img': [],
        'rescheduledTo': null,
        'status': 'scheduled',
        'taskId': taskId,
        'taskDate': Timestamp.fromDate(selectedDateTime), // ✅ Added taskDate field
      };

      // Create the task document
      await taskRef.set(taskData);

      // For one-time bookings, also update the parent booking status
      await _updateBookingStatusIfNeeded(selectedDateTime);

      print('✅ Task created successfully with ID: $taskId');
      print('📅 Task Date: ${DateFormat('MMM dd, yyyy at h:mm:ss a').format(selectedDateTime)} (${washDay})');
      print('📅 Calculated from wash day: $washDay');
      print('👤 Cleaner ID: ${widget.cleanerId}');
      print('📍 Day: $dayAbbreviation');

      // Show success message
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Task assigned to ${widget.cleanerName ?? 'cleaner'} for $dayAbbreviation at ${_formatTimeOfDay(_selectedTime!)}',
              style: TextStyle(color: Colors.white),
            ),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      print('❌ Error creating task: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error assigning task: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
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
          maxHeight: MediaQuery.of(context).size.height * 0.5,
          maxWidth: MediaQuery.of(context).size.width * 0.9,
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
                  Icon(Icons.access_time, color: Colors.white, size: 24.w),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Text(
                      'Select Time',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20.sp,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: widget.onCancel ?? () => Navigator.pop(context),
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
                      'Select time and assign task:',
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                    ),
                    SizedBox(height: 16.h),
                    
                    // Time Selection Button
                    Container(
                      width: double.infinity,
                      height: 48.h,
                      child: ElevatedButton.icon(
                        onPressed: _openTimePicker,
                        icon: Icon(
                          Icons.access_time,
                          color: _selectedTime != null ? Colors.white : Color(0xFFE86B2A),
                          size: 20.w,
                        ),
                        label: Text(
                          _selectedTime != null 
                            ? _formatTimeOfDay(_selectedTime!)
                            : 'Tap to select time',
                          style: TextStyle(
                            color: _selectedTime != null ? Colors.white : Color(0xFFE86B2A),
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _selectedTime != null 
                            ? Color(0xFFE86B2A) 
                            : Colors.white,
                          side: BorderSide(
                            color: Color(0xFFE86B2A),
                            width: 2,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          elevation: 0,
                        ),
                      ),
                    ),
                    
                    // Selected time display and validation
                    if (_selectedTime != null) ...[
                      SizedBox(height: 12.h),
                      Container(
                        width: double.infinity,
                        padding: EdgeInsets.all(12.w),
                        decoration: BoxDecoration(
                          color: Color(0xFFE86B2A).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8.r),
                          border: Border.all(
                            color: Color(0xFFE86B2A).withOpacity(0.3),
                          ),
                        ),
                        child: IntrinsicHeight(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.schedule, color: Color(0xFFE86B2A), size: 18.w),
                                  SizedBox(width: 8.w),
                                  Flexible(
                                    child: Text(
                                      'Selected Time',
                                      style: TextStyle(
                                        fontSize: 12.sp,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFFE86B2A),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: 6.h),
                              Text(
                                _formatTimeOfDay(_selectedTime!),
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.black87,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ] else ...[
                      SizedBox(height: 12.h),
                      Container(
                        width: double.infinity,
                        padding: EdgeInsets.all(10.w),
                        decoration: BoxDecoration(
                          color: Colors.orange.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6.r),
                          border: Border.all(
                            color: Colors.orange.withOpacity(0.3),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.info_outline, color: Colors.orange, size: 14.w),
                            SizedBox(width: 6.w),
                            Flexible(
                              child: Text(
                                'Please select a time to assign the task',
                                style: TextStyle(
                                  fontSize: 11.sp,
                                  color: Colors.orange[700],
                                  fontWeight: FontWeight.w500,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            
            // Action Buttons
            Container(
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(16.r),
                  bottomRight: Radius.circular(16.r),
                ),
              ),
              child: IntrinsicHeight(
                child: Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: widget.onCancel ?? () => Navigator.pop(context),
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.symmetric(vertical: 10.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(6.r),
                          ),
                        ),
                        child: Text(
                          'Cancel',
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 14.sp,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    
                    SizedBox(width: 10.w),
                    
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _selectedTime != null
                          ? () async {
                              // Create task sub-collection first
                              await _createTaskSubCollection();
                              
                              // Check if widget is still mounted before using context
                              if (mounted) {
                                // Then call the original onAssign callback
                                widget.onAssign?.call(_selectedTime!);
                                Navigator.pop(context);
                              }
                            }
                          : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _selectedTime != null
                            ? Color(0xFFE86B2A)
                            : Colors.grey,
                          padding: EdgeInsets.symmetric(vertical: 10.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(6.r),
                          ),
                          elevation: 0,
                        ),
                        child: Text(
                          'Assign',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14.sp,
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
      ),
    );
  }
}
