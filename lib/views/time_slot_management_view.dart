import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class TimeSlotManagementView extends StatefulWidget {
  const TimeSlotManagementView({super.key});

  @override
  State<TimeSlotManagementView> createState() => _TimeSlotManagementViewState();
}

class _TimeSlotManagementViewState extends State<TimeSlotManagementView> {
  final TextEditingController _startTimeController = TextEditingController();
  final TextEditingController _endTimeController = TextEditingController();
  
  TimeOfDay? _selectedStartTime;
  TimeOfDay? _selectedEndTime;
  bool _isAddingSlot = false;

  @override
  void dispose() {
    _startTimeController.dispose();
    _endTimeController.dispose();
    super.dispose();
  }

  Future<void> _selectStartTime() async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: _selectedStartTime ?? TimeOfDay.now(),
    );
    if (picked != null) {
      setState(() {
        _selectedStartTime = picked;
        _startTimeController.text = picked.format(context);
      });
    }
  }

  Future<void> _selectEndTime() async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: _selectedEndTime ?? TimeOfDay.now(),
    );
    if (picked != null) {
      setState(() {
        _selectedEndTime = picked;
        _endTimeController.text = picked.format(context);
      });
    }
  }

  Future<void> _addTimeSlot() async {
    if (_selectedStartTime == null || _selectedEndTime == null) {
      _showSnackBar('Please select start and end times', Colors.red);
      return;
    }

    // Validate time range
    if (_selectedStartTime!.hour > _selectedEndTime!.hour || 
        (_selectedStartTime!.hour == _selectedEndTime!.hour && 
         _selectedStartTime!.minute >= _selectedEndTime!.minute)) {
      _showSnackBar('End time must be after start time', Colors.red);
      return;
    }

    setState(() {
      _isAddingSlot = true;
    });

    try {
             final timeSlot = {
         'startTime': _formatTimeWithAMPM(_selectedStartTime!),
         'endTime': _formatTimeWithAMPM(_selectedEndTime!),
         'isActive': true,
         'createdAt': FieldValue.serverTimestamp(),
         'updatedAt': FieldValue.serverTimestamp(),
       };

             await FirebaseFirestore.instance
           .collection('time_slot')
           .add(timeSlot);

      _showSnackBar('Time slot added successfully!', Colors.green);
      
      // Clear form
      _clearForm();
      
    } catch (e) {
      _showSnackBar('Error adding time slot: $e', Colors.red);
    } finally {
      setState(() {
        _isAddingSlot = false;
      });
    }
  }

  void _clearForm() {
    _selectedStartTime = null;
    _selectedEndTime = null;
    _startTimeController.clear();
    _endTimeController.clear();
  }

  /// Formats TimeOfDay to 12-hour format with AM/PM
  String _formatTimeWithAMPM(TimeOfDay time) {
    final hour = time.hour;
    final minute = time.minute;
    
    // Convert to 12-hour format
    final hour12 = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour);
    final period = hour < 12 ? 'AM' : 'PM';
    
    // Format with leading zeros for minutes
    final minuteStr = minute.toString().padLeft(2, '0');
    
    return '$hour12:$minuteStr $period';
  }

  /// Compares two time strings in AM/PM format for sorting
  int _compareTimeStrings(String timeA, String timeB) {
    try {
      // Parse time strings like "9:00 AM", "5:30 PM"
      final aParts = timeA.split(' ');
      final bParts = timeB.split(' ');
      
      if (aParts.length != 2 || bParts.length != 2) {
        return timeA.compareTo(timeB); // Fallback to string comparison
      }
      
      final aTime = aParts[0]; // "9:00"
      final aPeriod = aParts[1]; // "AM"
      final bTime = bParts[0]; // "5:30"
      final bPeriod = bParts[1]; // "PM"
      
      // Convert to 24-hour format for comparison
      final a24Hour = _convertTo24Hour(aTime, aPeriod);
      final b24Hour = _convertTo24Hour(bTime, bPeriod);
      
      return a24Hour.compareTo(b24Hour);
    } catch (e) {
      // Fallback to string comparison if parsing fails
      return timeA.compareTo(timeB);
    }
  }

  /// Converts 12-hour time to 24-hour format for comparison
  int _convertTo24Hour(String time, String period) {
    final parts = time.split(':');
    if (parts.length != 2) return 0;
    
    int hour = int.tryParse(parts[0]) ?? 0;
    final minute = int.tryParse(parts[1]) ?? 0;
    
    // Handle 12 AM (midnight) and 12 PM (noon)
    if (period == 'AM') {
      if (hour == 12) hour = 0; // 12 AM = 0 hours
    } else if (period == 'PM') {
      if (hour != 12) hour += 12; // 1 PM = 13 hours, 2 PM = 14 hours, etc.
    }
    
    // Convert to minutes for easier comparison
    return hour * 60 + minute;
  }

  Future<void> _toggleTimeSlotStatus(String slotId, bool currentStatus) async {
         try {
       await FirebaseFirestore.instance
           .collection('time_slot')
           .doc(slotId)
           .update({
         'isActive': !currentStatus,
         'updatedAt': FieldValue.serverTimestamp(),
       });
      
      _showSnackBar(
        currentStatus ? 'Time slot deactivated' : 'Time slot activated', 
        Colors.green
      );
    } catch (e) {
      _showSnackBar('Error updating time slot: $e', Colors.red);
    }
  }

  Future<void> _deleteTimeSlot(String slotId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Time Slot'),
        content: const Text('Are you sure you want to delete this time slot?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

         if (confirmed == true) {
       try {
         await FirebaseFirestore.instance
             .collection('time_slot')
             .doc(slotId)
             .delete();
         
         _showSnackBar('Time slot deleted successfully!', Colors.green);
       } catch (e) {
         _showSnackBar('Error deleting time slot: $e', Colors.red);
       }
     }
  }

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Time Slot Management',
          style: TextStyle(
            fontSize: 20.sp,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: const Color(0xFF23A6B7),
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Column(
        children: [
          // Add Time Slot Form
          Container(
            margin: EdgeInsets.all(16.w),
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12.r),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                                 Text(
                   'Add New Time Slot',
                   style: TextStyle(
                     fontSize: 18.sp,
                     fontWeight: FontWeight.bold,
                     color: const Color(0xFF23A6B7),
                   ),
                 ),
                 SizedBox(height: 24.h),
                 
                                  // Time Selection Row
                 Row(
                   children: [
                     Expanded(
                       child: GestureDetector(
                         onTap: _selectStartTime,
                         child: AbsorbPointer(
                           child: TextFormField(
                             controller: _startTimeController,
                             decoration: InputDecoration(
                               labelText: 'Start Time',
                               hintText: 'Select start time',
                               border: OutlineInputBorder(
                                 borderRadius: BorderRadius.circular(8.r),
                               ),
                               prefixIcon: const Icon(Icons.access_time),
                               suffixIcon: const Icon(Icons.arrow_drop_down),
                               contentPadding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 16.h),
                             ),
                           ),
                         ),
                       ),
                     ),
                     SizedBox(width: 16.w),
                     Expanded(
                       child: GestureDetector(
                         onTap: _selectEndTime,
                         child: AbsorbPointer(
                           child: TextFormField(
                             controller: _endTimeController,
                             decoration: InputDecoration(
                               labelText: 'End Time',
                               hintText: 'Select end time',
                               border: OutlineInputBorder(
                                 borderRadius: BorderRadius.circular(8.r),
                               ),
                               prefixIcon: const Icon(Icons.access_time),
                               suffixIcon: const Icon(Icons.arrow_drop_down),
                               contentPadding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 16.h),
                             ),
                           ),
                         ),
                       ),
                     ),
                   ],
                 ),
                 SizedBox(height: 24.h),
                 
                 // Add Button
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _isAddingSlot ? null : _addTimeSlot,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF23A6B7),
                      padding: EdgeInsets.symmetric(vertical: 16.h),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8.r),
                      ),
                    ),
                    child: _isAddingSlot
                        ? SizedBox(
                            height: 20.h,
                            width: 20.h,
                            child: const CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          )
                        : Text(
                            'Add Time Slot',
                            style: TextStyle(
                              fontSize: 16.sp,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
          
          // Existing Time Slots
          Expanded(
                                      child: StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('time_slot')
                    .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                
                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      'Error: ${snapshot.error}',
                      style: TextStyle(color: Colors.red, fontSize: 16.sp),
                    ),
                  );
                }
                
                final timeSlots = snapshot.data?.docs ?? [];
                
                if (timeSlots.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.schedule,
                          size: 64.w,
                          color: Colors.grey[400],
                        ),
                        SizedBox(height: 16.h),
                        Text(
                          'No time slots found',
                          style: TextStyle(
                            fontSize: 18.sp,
                            color: Colors.grey[600],
                          ),
                        ),
                        SizedBox(height: 8.h),
                        Text(
                          'Add your first time slot above',
                          style: TextStyle(
                            fontSize: 14.sp,
                            color: Colors.grey[500],
                          ),
                        ),
                      ],
                    ),
                  );
                }
                
                                 // Sort time slots by start time (handling AM/PM format)
                 final sortedTimeSlots = List<QueryDocumentSnapshot>.from(timeSlots);
                 sortedTimeSlots.sort((a, b) {
                   final aData = a.data() as Map<String, dynamic>;
                   final bData = b.data() as Map<String, dynamic>;
                   
                   // Sort by start time
                   final aStartTime = aData['startTime'] ?? '';
                   final bStartTime = bData['startTime'] ?? '';
                   
                   // Convert AM/PM format to comparable values for sorting
                   return _compareTimeStrings(aStartTime, bStartTime);
                 });
                 
                 return ListView.builder(
                   padding: EdgeInsets.symmetric(horizontal: 16.w),
                   itemCount: sortedTimeSlots.length,
                   itemBuilder: (context, index) {
                     final slot = sortedTimeSlots[index].data() as Map<String, dynamic>;
                     final slotId = sortedTimeSlots[index].id;
                     final isActive = slot['isActive'] ?? true;
                     
                     return Container(
                       margin: EdgeInsets.only(bottom: 12.h),
                       decoration: BoxDecoration(
                         color: Colors.white,
                         borderRadius: BorderRadius.circular(12.r),
                         boxShadow: [
                           BoxShadow(
                             color: Colors.black.withOpacity(0.1),
                             blurRadius: 4,
                             offset: const Offset(0, 2),
                           ),
                         ],
                       ),
                       child: ListTile(
                         contentPadding: EdgeInsets.all(16.w),
                         leading: Container(
                           padding: EdgeInsets.all(8.w),
                           decoration: BoxDecoration(
                             color: isActive 
                                 ? const Color(0xFF23A6B7).withOpacity(0.1)
                                 : Colors.grey.withOpacity(0.1),
                             borderRadius: BorderRadius.circular(8.r),
                           ),
                           child: Icon(
                             Icons.schedule,
                             color: isActive 
                                 ? const Color(0xFF23A6B7)
                                 : Colors.grey,
                             size: 24.w,
                           ),
                         ),
                         title: Text(
                           'Time Slot: ${slot['startTime']} - ${slot['endTime']}',
                           style: TextStyle(
                             fontSize: 16.sp,
                             fontWeight: FontWeight.bold,
                             color: isActive ? Colors.black : Colors.grey[600],
                           ),
                         ),
                         subtitle: Text(
                           'Available for booking',
                           style: TextStyle(
                             fontSize: 14.sp,
                             color: isActive ? Colors.black87 : Colors.grey[600],
                           ),
                         ),
                         trailing: Row(
                           mainAxisSize: MainAxisSize.min,
                           children: [
                             // Toggle Status Button
                             IconButton(
                               onPressed: () => _toggleTimeSlotStatus(slotId, isActive),
                               icon: Icon(
                                 isActive ? Icons.pause_circle : Icons.play_circle,
                                 color: isActive ? Colors.orange : Colors.green,
                                 size: 24.w,
                               ),
                               tooltip: isActive ? 'Deactivate' : 'Activate',
                             ),
                             // Delete Button
                             IconButton(
                               onPressed: () => _deleteTimeSlot(slotId),
                               icon: Icon(
                                 Icons.delete,
                                 color: Colors.red,
                                 size: 24.w,
                               ),
                               tooltip: 'Delete',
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
      ),
    );
  }
}
