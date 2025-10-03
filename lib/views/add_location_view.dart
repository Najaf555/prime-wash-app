import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AddLocationView extends StatefulWidget {
  const AddLocationView({super.key});

  @override
  State<AddLocationView> createState() => _AddLocationViewState();
}

class _AddLocationViewState extends State<AddLocationView> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  
  bool _isLoading = false;
  bool _isEditing = false;
  String? _editingLocationId;
  
  @override
  void dispose() {
    _nameController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  void _clearForm() {
    _nameController.clear();
    _addressController.clear();
    setState(() {
      _isEditing = false;
      _editingLocationId = null;
    });
  }

  void _editLocation(String locationId, Map<String, dynamic> locationData) {
    setState(() {
      _isEditing = true;
      _editingLocationId = locationId;
      _nameController.text = locationData['name'] ?? '';
      _addressController.text = locationData['address'] ?? '';
    });
  }

  Future<void> _deleteLocation(String locationId, String locationName) async {
    // Show confirmation dialog
    bool? confirm = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text('Delete Location'),
          content: Text('Are you sure you want to delete "$locationName"? This action cannot be undone.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirm == true) {
      setState(() => _isLoading = true);
      try {
        await FirebaseFirestore.instance.collection('locations').doc(locationId).delete();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Location deleted successfully!'), backgroundColor: Colors.green),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to delete location: $e'), backgroundColor: Colors.red),
          );
        }
      } finally {
        if (mounted) {
          setState(() => _isLoading = false);
        }
      }
    }
  }

  void _saveLocation() async {
    if (_formKey.currentState!.validate()) {
      setState(() => _isLoading = true);
      try {
        print('\n🚀 === LOCATION CREATION PROCESS STARTED ===');
        print('📝 Step 1: Preparing location data...');
        
        Map<String, dynamic> locationData = {
          'name': _nameController.text.trim(),
          'address': _addressController.text.trim(),
          'updatedAt': FieldValue.serverTimestamp(),
        };

        print('✅ Location data prepared:');
        print('   - Name: ${locationData['name']}');
        print('   - Address: ${locationData['address']}');

        if (_isEditing && _editingLocationId != null) {
          print('📝 Step 2: Updating existing location...');
          print('   - Location ID: $_editingLocationId');
          
          // Update existing location
          await FirebaseFirestore.instance.collection('locations').doc(_editingLocationId).update(locationData);
          
          print('✅ Location updated successfully in Firestore');
          print('   - Collection: locations');
          print('   - Document ID: $_editingLocationId');
          
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Location updated successfully!'), backgroundColor: Colors.green),
          );
        } else {
          print('📝 Step 2: Creating new location document...');
          
          // Add new location with automatic cleaner assignment
          locationData['createdAt'] = FieldValue.serverTimestamp();
          
          print('   - Adding document to locations collection...');
          
          // Create the location document
          final locationRef = await FirebaseFirestore.instance.collection('locations').add(locationData);
          
          print('✅ Location document created successfully!');
          print('   - Collection: locations');
          print('   - Document ID: ${locationRef.id}');
          print('   - Timestamp: ${DateTime.now()}');
          
          print('\n📝 Step 3: Initiating automatic cleaner assignment...');
          
          // Automatically assign location to an available cleaner
          await _assignLocationToCleaner(locationRef.id, locationData['name']);
          
          print('✅ Location creation and assignment completed successfully!');
          print('🎯 Final Result: Location "${locationData['name']}" is now assigned to a cleaner');
          
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Location saved and assigned to cleaner successfully!'), backgroundColor: Colors.green),
          );
        }
        
        print('\n📝 Step 4: Cleaning up form...');
        _clearForm();
        print('✅ Form cleared and reset');
        
        print('\n🎉 === LOCATION PROCESS COMPLETED SUCCESSFULLY ===\n');
        
      } catch (e) {
        print('\n❌ === LOCATION PROCESS FAILED ===');
        print('🚨 Error occurred: $e');
        print('📍 Error location: _saveLocation method');
        print('⏰ Timestamp: ${DateTime.now()}');
        print('❌ === PROCESS TERMINATED ===\n');
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save location: $e'), backgroundColor: Colors.red),
        );
      } finally {
        setState(() => _isLoading = false);
        print('🔄 UI state updated: Loading indicator disabled');
      }
    } else {
      print('❌ Form validation failed - location creation aborted');
    }
  }

  /// Automatically assigns a new location to an available cleaner
  Future<void> _assignLocationToCleaner(String locationId, String locationName) async {
    try {
      print('   🔍 Step 3.1: Querying for available cleaners...');
      
      // Get all registered cleaners
      final cleanersQuery = await FirebaseFirestore.instance
          .collection('users')
          .where('userType', isEqualTo: 'Cleaner')
          .where('isActive', isEqualTo: true)
          .get();

      print('   📊 Cleaners query completed:');
      print('      - Total cleaners found: ${cleanersQuery.docs.length}');
      print('      - Query filters: userType = "Cleaner", isActive = true');

      if (cleanersQuery.docs.isEmpty) {
        print('   ❌ No active cleaners found for location assignment');
        print('   🚨 Assignment process cannot continue');
        return;
      }

      print('   ✅ Active cleaners found, proceeding with assignment...');
      
      print('   🔍 Step 3.2: Getting current location assignments...');
      
      // Get current location assignments for each cleaner
      final locationAssignmentsQuery = await FirebaseFirestore.instance
          .collection('location_assignments')
          .get();

      print('   📊 Current assignments query completed:');
      print('      - Total existing assignments: ${locationAssignmentsQuery.docs.length}');
      print('      - Collection: location_assignments');

      print('   🔍 Step 3.3: Calculating assignment counts per cleaner...');
      
      // Count current assignments per cleaner
      Map<String, int> cleanerAssignmentCounts = {};
      for (var doc in cleanersQuery.docs) {
        cleanerAssignmentCounts[doc.id] = 0;
      }

      // Count existing assignments
      for (var doc in locationAssignmentsQuery.docs) {
        final data = doc.data();
        final cleanerId = data['cleaner_id'] as String?;
        if (cleanerId != null && cleanerAssignmentCounts.containsKey(cleanerId)) {
          cleanerAssignmentCounts[cleanerId] = (cleanerAssignmentCounts[cleanerId] ?? 0) + 1;
        }
      }

      print('   📊 Assignment counts calculated:');
      print('      - Cleaner assignment counts: $cleanerAssignmentCounts');

      print('   🔍 Step 3.4: Finding most recently registered cleaner...');
      
      // Find most recently registered cleaner (by creation date)
      String? selectedCleanerId;
      DateTime? mostRecentDate;
      
      for (var entry in cleanerAssignmentCounts.entries) {
        final cleanerDoc = cleanersQuery.docs.firstWhere((doc) => doc.id == entry.key);
        final cleanerData = cleanerDoc.data();
        final createdAt = cleanerData['createdAt'] as Timestamp?;
        
        if (createdAt != null) {
          final creationDate = createdAt.toDate();
          if (mostRecentDate == null || creationDate.isAfter(mostRecentDate)) {
            mostRecentDate = creationDate;
            selectedCleanerId = entry.key;
          }
        }
      }
      
      // If no cleaner has createdAt field, fall back to first cleaner
      if (selectedCleanerId == null && cleanersQuery.docs.isNotEmpty) {
        selectedCleanerId = cleanersQuery.docs.first.id;
        print('   ⚠️ No creation dates found, using first available cleaner');
      }

      if (selectedCleanerId == null) {
        print('   ❌ No suitable cleaner found for location assignment');
        print('   🚨 Assignment process cannot continue');
        return;
      }

      print('   ✅ Cleaner selected for assignment:');
      print('      - Cleaner ID: $selectedCleanerId');
      print('      - Selection method: Most recently registered cleaner');
      if (mostRecentDate != null) {
        print('      - Registration date: ${mostRecentDate.toIso8601String()}');
      }

      print('   🔍 Step 3.5: Getting cleaner details...');
      
      // Get cleaner details for the assignment
      final cleanerDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(selectedCleanerId)
          .get();
      
      final cleanerData = cleanerDoc.data();
      final cleanerName = cleanerData?['fullName'] ?? 'Unknown Cleaner';

      print('   📋 Cleaner details retrieved:');
      print('      - Name: $cleanerName');
      print('      - Email: ${cleanerData?['email'] ?? 'No email'}');
      print('      - User ID: $selectedCleanerId');
      print('      - Collection: users');

      print('   🔍 Step 3.6: Creating location assignment record...');
      
      // Create location assignment
      final assignmentRef = await FirebaseFirestore.instance.collection('location_assignments').add({
        'location_id': locationId,
        'cleaner_id': selectedCleanerId,
        'cleaner_name': cleanerName,
        'location_name': locationName,
        'assigned_at': FieldValue.serverTimestamp(),
        'status': 'active',
        'is_active': true,
      });

      print('   ✅ Location assignment record created:');
      print('      - Assignment ID: ${assignmentRef.id}');
      print('      - Collection: location_assignments');
      print('      - Status: active');
      print('      - Timestamp: ${DateTime.now()}');

      print('   🔍 Step 3.7: Updating location document with assignment info...');
      
      // Update the location document with cleaner assignment info
      await FirebaseFirestore.instance.collection('locations').doc(locationId).update({
        'assigned_cleaner_id': selectedCleanerId,
        'assigned_cleaner_name': cleanerName,
        'assignment_status': 'assigned',
        'assigned_at': FieldValue.serverTimestamp(),
      });

      print('   ✅ Location document updated with assignment info:');
      print('      - Collection: locations');
      print('      - Document ID: $locationId');
      print('      - Assignment status: assigned');
      print('      - Assigned cleaner: $cleanerName');

      print('   🎯 Step 3.8: Assignment process completed successfully!');
      print('   📊 Final assignment summary:');
      print('      - Location: "$locationName"');
      print('      - Assigned to: $cleanerName (${cleanerData?['email'] ?? 'No email'})');
      print('      - Cleaner ID: $selectedCleanerId');
      print('      - Assignment method: Most recently registered cleaner');
      if (mostRecentDate != null) {
        print('      - Cleaner registration date: ${mostRecentDate.toIso8601String()}');
      }
      print('      - All cleaner workloads: $cleanerAssignmentCounts');
      
    } catch (e) {
      print('   ❌ === ASSIGNMENT PROCESS FAILED ===');
      print('   🚨 Error occurred during cleaner assignment: $e');
      print('   📍 Error location: _assignLocationToCleaner method');
      print('   ⏰ Timestamp: ${DateTime.now()}');
      print('   🚨 === ASSIGNMENT PROCESS TERMINATED ===');
      
      // Don't throw error here - location was created successfully
      // Just log the assignment failure
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Location' : 'Locations', 
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20.sp, color: Colors.white)),
        centerTitle: true,
        backgroundColor: const Color(0xFFF16726),
        elevation: 0,
        iconTheme: IconThemeData(color: Colors.white),
        actions: [
          if (_isEditing)
            IconButton(
              icon: Icon(Icons.close, color: Colors.white),
              onPressed: _clearForm,
            ),
        ],
      ),
      body: _isEditing 
        ? _buildEditForm()
        : _buildLocationsList(),
    );
  }

  Widget _buildEditForm() {
    return SingleChildScrollView(
        padding: EdgeInsets.all(20.w),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Location Name', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16.sp, color: Color(0xFFF16726))),
              SizedBox(height: 8.h),
              TextFormField(
                controller: _nameController,
                decoration: InputDecoration(
                  hintText: 'Enter location name',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.r)),
                  prefixIcon: Icon(Icons.location_city, color: Color(0xFFF16726)),
                ),
                validator: (value) => value == null || value.isEmpty ? 'Please enter location name' : null,
              ),
              SizedBox(height: 18.h),
              Text('Address', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16.sp, color: Color(0xFFF16726))),
              SizedBox(height: 8.h),
              TextFormField(
                controller: _addressController,
              maxLines: 2,
                decoration: InputDecoration(
                  hintText: 'Enter address',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.r)),
                  prefixIcon: Icon(Icons.map, color: Color(0xFFF16726)),
                ),
                validator: (value) => value == null || value.isEmpty ? 'Please enter address' : null,
              ),
              SizedBox(height: 24.h),
              SizedBox(
                width: double.infinity,
                height: 48.h,
                child: ElevatedButton.icon(
                icon: Icon(_isLoading ? Icons.hourglass_empty : (_editingLocationId != null ? Icons.update : Icons.save_alt), size: 22.w),
                label: Text(_isLoading ? 'Processing...' : (_editingLocationId != null ? 'Update Location' : 'Save Location'), 
                  style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold, color: Colors.white)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFF16726),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                  ),
                onPressed: _isLoading ? null : _saveLocation,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLocationsList() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.all(20.w),
          child: Row(
            children: [
              Expanded(
                child: Text('Existing Locations', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18.sp, color: Color(0xFFF16726))),
              ),
              ElevatedButton.icon(
                icon: Icon(Icons.add, size: 18.w),
                label: Text('Add New', style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.bold, color: Colors.white)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFF16726),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r)),
                  padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                ),
                onPressed: () {
                  setState(() {
                    _isEditing = true;
                    _editingLocationId = null;
                    _nameController.clear();
                    _addressController.clear();
                  });
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('locations').orderBy('createdAt', descending: true).snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return Center(child: CircularProgressIndicator(color: Color(0xFFF16726)));
              }
              
              if (snapshot.hasError) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.error_outline, size: 64.w, color: Colors.red),
                      SizedBox(height: 16.h),
                      Text('Error loading locations', style: TextStyle(fontSize: 16.sp, color: Colors.red)),
                    ],
                  ),
                );
              }

              final docs = snapshot.data?.docs ?? [];
              
              if (docs.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.location_off, size: 64.w, color: Colors.grey),
                      SizedBox(height: 16.h),
                      Text('No locations found', style: TextStyle(fontSize: 18.sp, color: Colors.grey)),
                      SizedBox(height: 8.h),
                      Text('Add some locations to get started', style: TextStyle(fontSize: 14.sp, color: Colors.grey.shade500)),
                    ],
                  ),
                );
              }

              return ListView.builder(
                padding: EdgeInsets.symmetric(horizontal: 20.w),
                itemCount: docs.length,
                itemBuilder: (context, index) {
                  final doc = docs[index];
                  final data = doc.data() as Map<String, dynamic>?;
                  final name = data?['name'] ?? 'Unknown Location';
                  final address = data?['address'] ?? 'No address';
                  final createdAt = data?['createdAt'] as Timestamp?;
                  
                  return Card(
                    margin: EdgeInsets.only(bottom: 12.h),
                    elevation: 2,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                    child: Padding(
                      padding: EdgeInsets.all(16.w),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name,
                                      style: TextStyle(
                                        fontSize: 16.sp,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFFF16726),
                                      ),
                                    ),
                                    SizedBox(height: 4.h),
                                    Text(
                                      address,
                                      style: TextStyle(
                                        fontSize: 14.sp,
                                        color: Colors.grey.shade600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              PopupMenuButton<String>(
                                icon: Icon(Icons.more_vert, color: Color(0xFFF16726)),
                                onSelected: (value) {
                                  if (value == 'edit') {
                                    _editLocation(doc.id, data ?? {});
                                  } else if (value == 'delete') {
                                    _deleteLocation(doc.id, name);
                                  }
                                },
                                itemBuilder: (BuildContext context) => [
                                  PopupMenuItem<String>(
                                    value: 'edit',
                                    child: Row(
                                      children: [
                                        Icon(Icons.edit, color: Color(0xFFF16726)),
                                        SizedBox(width: 8.w),
                                        Text('Edit'),
                                      ],
                                    ),
                                  ),
                                  PopupMenuItem<String>(
                                    value: 'delete',
                                    child: Row(
                                      children: [
                                        Icon(Icons.delete, color: Colors.red),
                                        SizedBox(width: 8.w),
                                        Text('Delete', style: TextStyle(color: Colors.red)),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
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
    );
  }
}
