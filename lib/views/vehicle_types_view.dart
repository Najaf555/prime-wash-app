import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class VehicleTypesView extends StatefulWidget {
  const VehicleTypesView({super.key});

  @override
  State<VehicleTypesView> createState() => _VehicleTypesViewState();
}

class _VehicleTypesViewState extends State<VehicleTypesView> {
  final TextEditingController _vehicleTypeController = TextEditingController();
  bool _isLoading = false;
  List<Map<String, dynamic>> _vehicleTypes = [];

  @override
  void initState() {
    super.initState();
    _loadVehicleTypes();
  }

  @override
  void dispose() {
    _vehicleTypeController.dispose();
    super.dispose();
  }

  Future<void> _loadVehicleTypes() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final QuerySnapshot snapshot = await FirebaseFirestore.instance
          .collection('vehicle_types')
          .orderBy('createdAt', descending: true)
          .get();

      setState(() {
        _vehicleTypes = snapshot.docs.map((doc) {
          final data = doc.data() as Map<String, dynamic>;
          return {
            'id': doc.id,
            ...data,
          };
        }).toList();
        _isLoading = false;
      });
    } catch (e) {
      print('Error loading vehicle types: $e');
      setState(() {
        _isLoading = false;
      });
      _showSnackBar('Error loading vehicle types: $e', Colors.red);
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

  void _showAddVehicleTypeDialog() {
    _vehicleTypeController.clear();

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(
            'Add Vehicle Type',
            style: TextStyle(
              fontSize: 20.sp,
              fontWeight: FontWeight.bold,
              color: Color(0xFF23A6B7),
            ),
          ),
                     content: Column(
             mainAxisSize: MainAxisSize.min,
             children: [
               TextField(
                 controller: _vehicleTypeController,
                 decoration: InputDecoration(
                   labelText: 'Vehicle Type Name',
                   hintText: 'e.g., Sedan, SUV, Truck',
                   border: OutlineInputBorder(
                     borderRadius: BorderRadius.circular(8.r),
                   ),
                   prefixIcon: Icon(Icons.directions_car),
                 ),
               ),
             ],
           ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: _addVehicleType,
              style: ElevatedButton.styleFrom(
                backgroundColor: Color(0xFF23A6B7),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8.r),
                ),
              ),
              child: Text('Add'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _addVehicleType() async {
    final vehicleTypeName = _vehicleTypeController.text.trim();

    if (vehicleTypeName.isEmpty) {
      _showSnackBar('Vehicle type name is required', Colors.red);
      return;
    }

    try {
      await FirebaseFirestore.instance.collection('vehicle_types').add({
        'name': vehicleTypeName,
        'isActive': true,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      Navigator.of(context).pop();
      _showSnackBar('Vehicle type added successfully!', Colors.green);
      _loadVehicleTypes();
    } catch (e) {
      print('Error adding vehicle type: $e');
      _showSnackBar('Error adding vehicle type: $e', Colors.red);
    }
  }

  Future<void> _toggleVehicleTypeStatus(String vehicleTypeId, bool currentStatus) async {
    try {
      await FirebaseFirestore.instance
          .collection('vehicle_types')
          .doc(vehicleTypeId)
          .update({
        'isActive': !currentStatus,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      _showSnackBar(
        'Vehicle type ${!currentStatus ? 'activated' : 'deactivated'} successfully!',
        Colors.green,
      );
      _loadVehicleTypes();
    } catch (e) {
      print('Error updating vehicle type status: $e');
      _showSnackBar('Error updating vehicle type status: $e', Colors.red);
    }
  }

  Future<void> _deleteVehicleType(String vehicleTypeId) async {
    try {
      await FirebaseFirestore.instance
          .collection('vehicle_types')
          .doc(vehicleTypeId)
          .delete();

      _showSnackBar('Vehicle type deleted successfully!', Colors.green);
      _loadVehicleTypes();
    } catch (e) {
      print('Error deleting vehicle type: $e');
      _showSnackBar('Error deleting vehicle type: $e', Colors.red);
    }
  }

  Widget _buildVehicleTypeCard(Map<String, dynamic> vehicleType) {
    final isActive = vehicleType['isActive'] ?? true;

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
      child: ListTile(
        contentPadding: EdgeInsets.all(16.w),
        leading: Container(
          width: 50.w,
          height: 50.w,
          decoration: BoxDecoration(
            color: isActive ? Color(0xFF23A6B7) : Colors.grey[400],
            borderRadius: BorderRadius.circular(8.r),
          ),
          child: Icon(
            Icons.directions_car,
            color: Colors.white,
            size: 24.w,
          ),
        ),
        title: Text(
          vehicleType['name'] ?? 'Unknown',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16.sp,
            color: isActive ? Colors.black87 : Colors.grey[600],
          ),
        ),
                 subtitle: Container(
           margin: EdgeInsets.only(top: 4.h),
           child: Container(
             padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
             decoration: BoxDecoration(
               color: isActive ? Colors.green.withOpacity(0.1) : Colors.red.withOpacity(0.1),
               borderRadius: BorderRadius.circular(12.r),
             ),
             child: Text(
               isActive ? 'Active' : 'Inactive',
               style: TextStyle(
                 fontSize: 10.sp,
                 color: isActive ? Colors.green : Colors.red,
                 fontWeight: FontWeight.bold,
               ),
             ),
           ),
         ),
        trailing: PopupMenuButton<String>(
          icon: Icon(Icons.more_vert),
          onSelected: (value) {
            switch (value) {
              case 'toggle':
                _toggleVehicleTypeStatus(vehicleType['id'], isActive);
                break;
              case 'delete':
                _showDeleteConfirmation(vehicleType['id'], vehicleType['name']);
                break;
            }
          },
          itemBuilder: (context) => [
            PopupMenuItem(
              value: 'toggle',
              child: Row(
                children: [
                  Icon(
                    isActive ? Icons.block : Icons.check_circle,
                    color: isActive ? Colors.red : Colors.green,
                    size: 18.w,
                  ),
                  SizedBox(width: 8.w),
                  Text(isActive ? 'Deactivate' : 'Activate'),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'delete',
              child: Row(
                children: [
                  Icon(Icons.delete, color: Colors.red, size: 18.w),
                  SizedBox(width: 8.w),
                  Text('Delete'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showDeleteConfirmation(String vehicleTypeId, String vehicleTypeName) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text('Delete Vehicle Type'),
          content: Text('Are you sure you want to delete "$vehicleTypeName"? This action cannot be undone.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop();
                _deleteVehicleType(vehicleTypeId);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8.r),
                ),
              ),
              child: Text('Delete'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: Color(0xFF23A6B7)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Vehicle Types Management',
          style: TextStyle(
            color: Colors.black87,
            fontSize: 20.sp,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            onPressed: _loadVehicleTypes,
            icon: Icon(Icons.refresh, color: Color(0xFF23A6B7)),
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: Column(
        children: [
          // Header with Add Button
          Container(
            padding: EdgeInsets.all(16.w),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Manage Vehicle Types',
                    style: TextStyle(
                      fontSize: 18.sp,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: _showAddVehicleTypeDialog,
                  icon: Icon(Icons.add, color: Colors.white),
                  label: Text('Add Vehicle Type'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Color(0xFF23A6B7),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8.r),
                    ),
                  ),
                ),
              ],
            ),
          ),
          
          // Vehicle Types List
          Expanded(
            child: _isLoading
                ? Center(
                    child: CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF23A6B7)),
                    ),
                  )
                : _vehicleTypes.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.directions_car_outlined,
                              size: 64.w,
                              color: Colors.grey[400],
                            ),
                            SizedBox(height: 16.h),
                            Text(
                              'No Vehicle Types Found',
                              style: TextStyle(
                                fontSize: 18.sp,
                                color: Colors.grey[600],
                              ),
                            ),
                            SizedBox(height: 8.h),
                            Text(
                              'Add your first vehicle type to get started',
                              style: TextStyle(
                                fontSize: 14.sp,
                                color: Colors.grey[500],
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: EdgeInsets.symmetric(horizontal: 16.w),
                        itemCount: _vehicleTypes.length,
                        itemBuilder: (context, index) {
                          return _buildVehicleTypeCard(_vehicleTypes[index]);
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
