import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../widget/custom_datetime_picker.dart';
import 'payment_method_view.dart';
import 'location_view.dart';

class BookDetailsPck extends StatefulWidget {
  final String? packageName;
  final String? packagePrice;
  final String? packageDescription;
  final List<String>? packageFeatures;
  final String? packageId;
  
  const BookDetailsPck({
    super.key,
    this.packageName,
    this.packagePrice,
    this.packageDescription,
    this.packageFeatures,
    this.packageId,
  });

  @override
  State<BookDetailsPck> createState() => _BookDetailsPckState();
}

class _BookDetailsPckState extends State<BookDetailsPck> {
  int selectedDay = 1;
  int? selectedTime;
  bool autoRenew = true;
  
  // Multiple day selection variables
  List<int> selectedDays = [];
  int? packageFrequency;
  final TextEditingController locationController = TextEditingController();
  String? _userId;

  // Vehicle type dropdown variables (now from package data)
  List<Map<String, dynamic>> _vehicleTypes = [];
  String? _selectedVehicleType;
  bool _isLoadingVehicleTypes = false;
  
  // Package data for vehicle type prices
  Map<String, dynamic>? _packageData;
  double? _selectedVehicleTypePrice;
  
  // Vehicle quantity and total cost
  int _vehicleQuantity = 1;
  double _totalCost = 0.0;
  
  // Location dropdown variables
  List<Map<String, dynamic>> _locations = [];
  String? _selectedLocationId;
  bool _isLoadingLocations = false;

  final List<String> days = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Sat'];
  List<Map<String, dynamic>> _timeSlots = [];
  bool _isLoadingTimeSlots = false;

  DateTime? startDate;
  DateTime? endDate;

  @override
  void initState() {
    super.initState();
    _getCurrentUser();
    _loadVehicleTypes();
    _loadPackageData();
    _loadLocations();
    _loadTimeSlots();
    
    // Initialize total cost with package price if available
    if (widget.packagePrice != null) {
      final priceString = widget.packagePrice!.replaceAll('\$', '');
      final price = double.tryParse(priceString);
      if (price != null) {
        _totalCost = price;
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Refresh user's selected location when dependencies change
    // This ensures the location is updated when returning from location selection
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_userId != null && _locations.isNotEmpty) {
        _loadUserSelectedLocation();
      }
    });
  }

  /// Updates the total cost based on vehicle quantity and selected price
  void _updateTotalCost() {
    debugPrint('🔄 Updating total cost...');
    debugPrint('💰 Selected vehicle type price: $_selectedVehicleTypePrice');
    debugPrint('🚗 Vehicle quantity: $_vehicleQuantity');
    
    if (_selectedVehicleTypePrice != null) {
      setState(() {
        _totalCost = _selectedVehicleTypePrice! * _vehicleQuantity;
      });
      debugPrint('💵 Total cost updated to: $_totalCost');
    } else {
      debugPrint('❌ Cannot update total cost - no vehicle type price selected');
    }
  }

  /// Increases vehicle quantity
  void _increaseVehicleQuantity() {
    if (_vehicleQuantity < 10) { // Limit to 10 vehicles
      setState(() {
        _vehicleQuantity++;
        _updateTotalCost();
      });
    }
  }

  /// Decreases vehicle quantity
  void _decreaseVehicleQuantity() {
    if (_vehicleQuantity > 1) { // Minimum 1 vehicle
      setState(() {
        _vehicleQuantity--;
        _updateTotalCost();
      });
    }
  }

  /// Handles day selection with frequency limit
  void _toggleDaySelection(int dayIndex) {
    setState(() {
      if (_isOneTimePackage()) {
        // For one-time packages: only allow switching between days, no deselection
        selectedDays.clear();
        selectedDays.add(dayIndex);
      } else {
        // Handle subscription packages with normal toggle behavior
        if (selectedDays.contains(dayIndex)) {
          // Remove day if already selected
          selectedDays.remove(dayIndex);
        } else {
          // Handle different frequency scenarios
          if (packageFrequency == 1) {
            // For frequency = 1, directly swap to the new day (radio button behavior)
            selectedDays.clear();
            selectedDays.add(dayIndex);
          } else if (packageFrequency != null && selectedDays.length < packageFrequency!) {
            // For multiple frequency, add day if under limit
            selectedDays.add(dayIndex);
          } else if (packageFrequency == null) {
            // If no frequency set, allow single selection (fallback)
            selectedDays.clear();
            selectedDays.add(dayIndex);
          }
        }
      }
    });
  }

  /// Converts day indices to day names
  List<String> _convertIndicesToDayNames(List<int> dayIndices) {
    return dayIndices.map((index) => days[index]).toList();
  }

  /// Checks if the current package is a one-time service
  bool _isOneTimePackage() {
    if (widget.packageId == null) return false;
    return widget.packageId!.contains('one_time') ||
           widget.packageName == 'In & Out Wash' ||
           widget.packageName == 'Interior Deep Cleaning' ||
           widget.packageName == 'Exterior Polishing';
  }

  /// Gets the price for the selected vehicle type from vehicle types data
  double? _getVehicleTypePrice(String? vehicleTypeId) {
    if (vehicleTypeId == null) return null;
    
    debugPrint('🔍 Getting price for vehicle type ID: $vehicleTypeId');
    debugPrint('📊 Available vehicle types: ${_vehicleTypes.length}');
    debugPrint('📋 Vehicle types data: $_vehicleTypes');
    
    final vehicleType = _vehicleTypes.firstWhere(
      (vt) => vt['id'] == vehicleTypeId,
      orElse: () => {},
    );
    
    debugPrint('🎯 Found vehicle type: $vehicleType');
    
    if (vehicleType.isNotEmpty) {
      final price = (vehicleType['price'] as dynamic?)?.toDouble();
      debugPrint('💰 Extracted price: $price');
      debugPrint('💰 Price type: ${vehicleType['price'].runtimeType}');
      return price;
    }
    
    debugPrint('❌ No matching vehicle type found');
    return null;
  }

  Future<void> _getCurrentUser() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      setState(() {
        _userId = user.uid;
      });
    }
  }

  /// Loads package data (kept for future use)
  Future<void> _loadPackageData() async {
    if (widget.packageId != null) {
      try {
        debugPrint('Loading package data for ID: ${widget.packageId}');
        final doc = await FirebaseFirestore.instance
            .collection('packages')
            .doc(widget.packageId)
            .get();
        
        if (doc.exists) {
          final data = doc.data();
          debugPrint('Package data loaded: ${data?['name']}');
          setState(() {
            _packageData = data;
            packageFrequency = data?['frequency'];
            debugPrint('Package frequency: $packageFrequency');
          });
        } else {
          debugPrint('Package document does not exist');
        }
      } catch (e) {
        // Error loading package data - silently handle
        debugPrint('Error loading package data: $e');
      }
    } else {
      debugPrint('No package ID provided');
    }
  }

  /// Loads vehicle types from package data (packages collection)
  Future<void> _loadVehicleTypes() async {
    setState(() {
      _isLoadingVehicleTypes = true;
    });
    
    try {
      if (widget.packageId != null) {
        // Fetch package data to get vehicle types and prices
        final doc = await FirebaseFirestore.instance
            .collection('packages')
            .doc(widget.packageId)
            .get();
        
        if (doc.exists) {
          final packageData = doc.data() as Map<String, dynamic>;
          final vehicleTypesPrices = packageData['vehicleTypesPrices'] as List<dynamic>?;
          
          if (vehicleTypesPrices != null && vehicleTypesPrices.isNotEmpty) {
            debugPrint('📦 Raw vehicle types data: $vehicleTypesPrices');
            
            setState(() {
              _vehicleTypes = vehicleTypesPrices.map((item) {
                final mappedItem = {
                  'id': item['vehicleTypeId'] as String,
                  'name': item['vehicleTypeName'] as String,
                  'price': (item['price'] as dynamic).toDouble(),
                };
                debugPrint('🔄 Mapped vehicle type: $mappedItem');
                debugPrint('🔍 Item keys: ${item.keys}');
                debugPrint('🔍 Item values: ${item.values}');
                debugPrint('🔍 Price type: ${item['price'].runtimeType}');
                return mappedItem;
              }).toList();
              
              // Sort by name alphabetically
              _vehicleTypes.sort((a, b) => (a['name'] ?? '').compareTo(b['name'] ?? ''));
              
              _isLoadingVehicleTypes = false;
            });
            
            debugPrint('✅ Loaded ${_vehicleTypes.length} vehicle types from package data');
            debugPrint('📋 Final vehicle types array: $_vehicleTypes');
          } else {
            debugPrint('⚠️ No vehicle types found in package data');
            setState(() {
              _vehicleTypes = [];
              _isLoadingVehicleTypes = false;
            });
          }
        } else {
          debugPrint('❌ Package document not found');
          setState(() {
            _vehicleTypes = [];
            _isLoadingVehicleTypes = false;
          });
        }
      } else {
        debugPrint('❌ No package ID provided');
        setState(() {
          _vehicleTypes = [];
          _isLoadingVehicleTypes = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading vehicle types from package: $e');
      setState(() {
        _vehicleTypes = [];
        _isLoadingVehicleTypes = false;
      });
      // Only show SnackBar if the widget is still mounted
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading vehicle types: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  /// Loads locations from Firestore locations collection
  Future<void> _loadLocations() async {
    setState(() {
      _isLoadingLocations = true;
    });
    
    try {
      debugPrint('🔍 Loading locations from Firestore...');
      final querySnapshot = await FirebaseFirestore.instance
          .collection('locations')
          .orderBy('name')
          .get();
      
      if (querySnapshot.docs.isNotEmpty) {
        final locations = querySnapshot.docs.map((doc) {
          final data = doc.data();
          return {
            'id': doc.id,
            'name': data['name'] ?? 'Unknown Location',
            'address': data['address'] ?? 'No Address',
          };
        }).toList();
        
        setState(() {
          _locations = locations;
          _isLoadingLocations = false;
        });
        
        debugPrint('✅ Loaded ${locations.length} locations from Firestore');
        debugPrint('📋 Locations: ${locations.map((l) => '${l['name']} (${l['address']})').join(', ')}');
        
        // After loading locations, load user's selected location
        await _loadUserSelectedLocation();
      } else {
        debugPrint('⚠️ No locations found in Firestore');
        setState(() {
          _locations = [];
          _isLoadingLocations = false;
        });
      }
    } catch (e) {
      debugPrint('❌ Error loading locations: $e');
      setState(() {
        _locations = [];
        _isLoadingLocations = false;
      });
    }
  }

  /// Loads user's previously selected location from their Firestore document
  Future<void> _loadUserSelectedLocation() async {
    try {
      if (_userId != null) {
        debugPrint('📍 Loading user\'s selected location...');
        
        final userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(_userId)
            .get();
        
        if (userDoc.exists) {
          final userData = userDoc.data();
          final locationData = userData?['location'] as Map<String, dynamic>?;
          
          if (locationData != null) {
            final locationId = locationData['locationId'] as String?;
            final locationName = locationData['locationName'] as String?;
            final address = locationData['address'] as String?;
            
            if (locationId != null && locationName != null && address != null) {
              // Check if the location still exists in the locations list
              final locationExists = _locations.any((loc) => loc['id'] == locationId);
              
              if (locationExists) {
                setState(() {
                  _selectedLocationId = locationId;
                  locationController.text = '$locationName - $address';
                });
                
                debugPrint('✅ Loaded user\'s selected location:');
                debugPrint('   - Location ID: $locationId');
                debugPrint('   - Location Name: $locationName');
                debugPrint('   - Address: $address');
              } else {
                debugPrint('⚠️ User\'s selected location no longer exists in locations list');
                // Clear the selection if location doesn't exist
                setState(() {
                  _selectedLocationId = null;
                  locationController.text = '';
                });
              }
            } else {
              debugPrint('ℹ️ No valid location data found in user document');
            }
          } else {
            debugPrint('ℹ️ No location data found in user document');
          }
        } else {
          debugPrint('ℹ️ User document does not exist');
        }
      } else {
        debugPrint('ℹ️ No user ID available to load selected location');
      }
    } catch (e) {
      debugPrint('❌ Error loading user\'s selected location: $e');
    }
  }

  /// Loads time slots from Firestore time_slot collection
  Future<void> _loadTimeSlots() async {
    setState(() {
      _isLoadingTimeSlots = true;
    });
    
    try {
      debugPrint('🕐 Loading time slots from Firestore...');
      final querySnapshot = await FirebaseFirestore.instance
          .collection('time_slot')
          .where('isActive', isEqualTo: true)
          .get();
      
      if (querySnapshot.docs.isNotEmpty) {
        final timeSlots = querySnapshot.docs.map((doc) {
          final data = doc.data();
          return {
            'id': doc.id,
            'startTime': data['startTime'] ?? '00:00',
            'endTime': data['endTime'] ?? '00:00',
            'isActive': data['isActive'] ?? true,
          };
        }).toList();
        
        // Sort time slots by start time
        timeSlots.sort((a, b) {
          final aStart = a['startTime'] as String;
          final bStart = b['startTime'] as String;
          return aStart.compareTo(bStart);
        });
        
        setState(() {
          _timeSlots = timeSlots;
          _isLoadingTimeSlots = false;
        });
        
        debugPrint('✅ Loaded ${timeSlots.length} time slots from Firestore');
        debugPrint('📋 Time slots: ${timeSlots.map((ts) => '${ts['startTime']} - ${ts['endTime']}').join(', ')}');
      } else {
        debugPrint('⚠️ No time slots found in Firestore');
        setState(() {
          _timeSlots = [];
          _isLoadingTimeSlots = false;
        });
      }
    } catch (e) {
      debugPrint('❌ Error loading time slots: $e');
      setState(() {
        _timeSlots = [];
        _isLoadingTimeSlots = false;
      });
    }
  }

  /// Get location name by location ID
  String _getLocationName(String locationId) {
    final location = _locations.firstWhere(
      (loc) => loc['id'] == locationId,
      orElse: () => {'name': 'Unknown Location'},
    );
    return location['name'] ?? 'Unknown Location';
  }

  /// Get location address by location ID
  String _getLocationAddress(String locationId) {
    final location = _locations.firstWhere(
      (loc) => loc['id'] == locationId,
      orElse: () => {'address': 'No Address Available'},
    );
    return location['address'] ?? 'No Address Available';
  }

  @override
  void dispose() {
    locationController.dispose();
    super.dispose();
  }

  Future<void> pickDate({required bool isStart}) async {
    DateTime initialDate = DateTime.now();
    DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() {
        if (isStart) {
          startDate = picked;
        } else {
          endDate = picked;
        }
      });
    }
  }

  /// Handles location selection from dropdown
  void _onLocationChanged(String? locationId) {
    if (locationId != null) {
      final selectedLocation = _locations.firstWhere(
        (location) => location['id'] == locationId,
        orElse: () => {'id': '', 'name': 'Unknown', 'address': 'No Address'},
      );
      
      setState(() {
        _selectedLocationId = locationId;
        locationController.text = '${selectedLocation['name']} - ${selectedLocation['address']}';
      });
      
      debugPrint('📍 Location selected: ${selectedLocation['name']} (${selectedLocation['address']})');
    }
  }

  /// Navigate to location selection screen
  Future<void> _navigateToLocationSelection() async {
    try {
      debugPrint('🧭 Navigating to location selection screen...');
      
      // Import the location view
      final result = await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const LocationView(),
        ),
      );
      
      // Handle the result when returning from location selection
      if (result != null && result is Map<String, dynamic>) {
        final locationId = result['locationId'] as String?;
        final locationName = result['locationName'] as String?;
        final address = result['address'] as String?;
        
        if (locationId != null && locationName != null && address != null) {
          debugPrint('📍 Location selection result received:');
          debugPrint('   - Location ID: $locationId');
          debugPrint('   - Location Name: $locationName');
          debugPrint('   - Address: $address');
          
          // Update the local state
          setState(() {
            _selectedLocationId = locationId;
            locationController.text = '$locationName - $address';
          });
          
          // Show success message
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Location updated: $locationName'),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 2),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('❌ Error navigating to location selection: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error opening location selection: $e'),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: Padding(
          padding: EdgeInsets.only(left: 12.w),
          child: GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 44.w,
              height: 44.h,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.black26, width: 1.w),
                color: Colors.white,
              ),
              child: Center(
                child: Icon(Icons.arrow_back_ios_new_rounded, color: Colors.black, size: 22.sp),
              ),
            ),
          ),
        ),
        title: Text('Booking Details', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 18.sp)),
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
      backgroundColor: Colors.white,
      body: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 18.w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(height: 8.h),
              // Custom Stepper
              Padding(
                padding: EdgeInsets.only(top: 8.h, bottom: 8.h),
                child: Center(
                  child: SizedBox(
                    width: 260.w,
                    child: Column(
                      children: [
                        SizedBox(
                          height: 16.h,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              _StepperCircle(isFilled: false, size: 16.r),
                              Expanded(
                                child: Container(
                                  height: 2.h,
                                  color: Color(0xFFE86B2A),
                                ),
                              ),
                              _StepperCircle(isFilled: true, size: 16.r),
                              Expanded(
                                child: Container(
                                  height: 2.h,
                                  color: Color(0xFFE86B2A),
                                ),
                              ),
                              _StepperCircle(isFilled: true, size: 16.r),
                            ],
                          ),
                        ),
                        SizedBox(height: 8.h),
                        Row(
                          children: [
                            SizedBox(
                              width: 60.w,
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  'Booking',
                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11.sp),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 80.w,
                              child: Align(
                                alignment: Alignment.center,
                                child: Text(
                                  'Payment',
                                  style: TextStyle(color: Colors.black54, fontWeight: FontWeight.w500, fontSize: 11.sp),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 80.w,
                              child: Text(
                                'Confirmation',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: Colors.black54, fontWeight: FontWeight.w500, fontSize: 11.sp),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              SizedBox(height: 18.h),
              Center(
                child: Text(
                  'Please fill Out the details below',
                  style: TextStyle(fontSize: 15.sp, color: Colors.black87),
                ),
              ),
              SizedBox(height: 24.h),
              Text('Cleaning Days', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16.sp)),
              if (_isOneTimePackage()) ...[
                SizedBox(height: 4.h),
                Text(
                  selectedDays.isEmpty 
                      ? 'Select one day for your one-time service'
                      : 'Selected: ${days[selectedDays.first]} - tap another day to change',
                  style: TextStyle(fontSize: 12.sp, color: Colors.grey[600]),
                ),
              ] else if (packageFrequency != null) ...[
                SizedBox(height: 4.h),
                Text(
                  'Select up to $packageFrequency ${packageFrequency == 1 ? 'day' : 'days'}',
                  style: TextStyle(fontSize: 12.sp, color: Colors.grey[600]),
                ),
              ],
              SizedBox(height: 12.h),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: List.generate(days.length, (i) {
                  final selected = selectedDays.contains(i);
                  final isOneTime = _isOneTimePackage();
                  final hasSelection = selectedDays.isNotEmpty;
                  
                  final canSelect = isOneTime 
                      ? true // For one-time: all days are clickable (but non-selected will be visually disabled)
                      : (packageFrequency == null || 
                         packageFrequency == 1 || 
                         selectedDays.length < packageFrequency! || 
                         selected);
                  
                  // For one-time packages: visual styling based on selection state
                  final isDisabled = isOneTime && hasSelection && !selected;
                  
                  return SizedBox(
                    width: 54.w,
                    height: 40.h,
                    child: GestureDetector(
                      onTap: canSelect ? () => _toggleDaySelection(i) : null,
                      child: Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: selected 
                              ? const Color(0xFF23A6B7) 
                              : isDisabled 
                                  ? Colors.grey[100] 
                                  : Colors.transparent,
                          border: Border.all(
                            color: selected 
                                ? const Color(0xFF23A6B7) 
                                : isDisabled 
                                    ? Colors.grey[300]! 
                                    : const Color(0xFF23A6B7),
                            style: BorderStyle.solid,
                          ),
                          borderRadius: BorderRadius.circular(20.r),
                        ),
                        child: Text(
                          days[i],
                          style: TextStyle(
                            color: selected 
                                ? Colors.white 
                                : isDisabled 
                                    ? Colors.grey[400]!
                                    : const Color(0xFF23A6B7),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
              SizedBox(height: 24.h),
              Text('Select Date & Vehicle Type', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16.sp)),
              SizedBox(height: 12.h),
              // Date Selection Row
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () async {
                        await showDialog(
                          context: context,
                          builder: (context) => CustomDateTimePicker(
                            initialStartDate: startDate,
                            initialEndDate: endDate,
                            onDone: (s, e, st, et) {
                              setState(() {
                                startDate = s;
                                endDate = e;
                              });
                            },
                          ),
                        );
                      },
                      child: Container(
                        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
                        decoration: BoxDecoration(
                          border: Border.all(color: const Color(0xFF23A6B7)),
                          borderRadius: BorderRadius.circular(20.r),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.calendar_today, color: Color(0xFF23A6B7), size: 18.sp),
                            SizedBox(width: 8.w),
                            Expanded(
                              child: Text(
                                startDate != null
                                    ? '${startDate!.day}/${_monthName(startDate!.month).substring(0, 3)}/${startDate!.year.toString().substring(2)}'
                                    : 'Starting Date',
                                style: TextStyle(fontSize: 14.sp, color: Colors.black87),
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              
              SizedBox(height: 16.h),
              
              // Vehicle Type Selection Row
              Row(
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: const Color(0xFF23A6B7)),
                        borderRadius: BorderRadius.circular(20.r),
                      ),
                      child: DropdownButtonFormField<String>(
                        value: _selectedVehicleType,
                        isExpanded: true,
                        decoration: InputDecoration(
                          contentPadding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
                          border: InputBorder.none,
                          hintText: 'Vehicle Type',
                          hintStyle: TextStyle(
                            color: Colors.grey,
                            fontSize: 14.sp,
                          ),
                          prefixIcon: Icon(Icons.directions_car, color: Color(0xFF23A6B7), size: 18.sp),
                        ),
                        style: TextStyle(
                          color: _selectedVehicleType != null ? const Color(0xFF23A6B7) : Colors.grey,
                          fontWeight: FontWeight.w500,
                          fontSize: 14.sp,
                        ),
                        onChanged: (String? newValue) {
                          debugPrint('🚗 Vehicle type changed to: $newValue');
                              setState(() {
                            _selectedVehicleType = newValue;
                            _selectedVehicleTypePrice = _getVehicleTypePrice(newValue);
                            debugPrint('💰 Selected vehicle type price: $_selectedVehicleTypePrice');
                            _updateTotalCost(); // Update total cost when vehicle type changes
                            debugPrint('💵 Total cost updated: $_totalCost');
                              });
                            },
                        items: _isLoadingVehicleTypes
                            ? [
                                DropdownMenuItem<String>(
                                  value: null,
                                  child: Text(
                                    'Loading...',
                                    style: TextStyle(color: Colors.grey, fontSize: 14.sp),
                                  ),
                                ),
                              ]
                            : _vehicleTypes.map<DropdownMenuItem<String>>((Map<String, dynamic> vehicleType) {
                                debugPrint('🎯 Creating dropdown item: ${vehicleType['name']} (ID: ${vehicleType['id']}, Price: ${vehicleType['price']})');
                                return DropdownMenuItem<String>(
                                  value: vehicleType['id'],
                                  child: Text(
                                    vehicleType['name'] ?? 'Unknown',
                                    style: TextStyle(
                                      color: const Color(0xFF23A6B7),
                                      fontSize: 14.sp,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                              }).toList(),
                      ),
                    ),
                  ),
                  
                  SizedBox(width: 12.w),
                  
                  // Vehicle Quantity Controls
                  Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: const Color(0xFF23A6B7)),
                          borderRadius: BorderRadius.circular(20.r),
                        ),
                        child: Row(
                      mainAxisSize: MainAxisSize.min,
                          children: [
                        // Minus Button
                        GestureDetector(
                          onTap: _decreaseVehicleQuantity,
                          child: Container(
                            width: 40.w,
                            height: 40.h,
                            decoration: BoxDecoration(
                              color: _vehicleQuantity > 1 ? const Color(0xFF23A6B7) : Colors.grey.shade300,
                              borderRadius: BorderRadius.only(
                                topLeft: Radius.circular(20.r),
                                bottomLeft: Radius.circular(20.r),
                              ),
                            ),
                            child: Icon(
                              Icons.remove,
                              color: _vehicleQuantity > 1 ? Colors.white : Colors.grey.shade600,
                              size: 20.sp,
                            ),
                          ),
                        ),
                        
                        // Quantity Display
                        Container(
                          width: 50.w,
                          height: 40.h,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            border: Border.symmetric(
                              horizontal: BorderSide(color: const Color(0xFF23A6B7)),
                            ),
                          ),
                          child: Center(
                              child: Text(
                              '$_vehicleQuantity',
                              style: TextStyle(
                                fontSize: 16.sp,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF23A6B7),
                              ),
                            ),
                          ),
                        ),
                        
                        // Plus Button
                        GestureDetector(
                          onTap: _increaseVehicleQuantity,
                          child: Container(
                            width: 40.w,
                            height: 40.h,
                            decoration: BoxDecoration(
                              color: _vehicleQuantity < 10 ? const Color(0xFF23A6B7) : Colors.grey.shade300,
                              borderRadius: BorderRadius.only(
                                topRight: Radius.circular(20.r),
                                bottomRight: Radius.circular(20.r),
                              ),
                            ),
                            child: Icon(
                              Icons.add,
                              color: _vehicleQuantity < 10 ? Colors.white : Colors.grey.shade600,
                              size: 20.sp,
                            ),
                              ),
                            ),
                          ],
                    ),
                  ),
                ],
              ),
              SizedBox(height: 24.h),
              Text('Cleaning time', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16.sp)),
              SizedBox(height: 12.h),
              LayoutBuilder(
                builder: (context, constraints) {
                  double gap = 12.w;
                  double buttonWidth = (constraints.maxWidth - gap) / 2;
                  return _isLoadingTimeSlots
                      ? Row(
                          children: [
                            Expanded(
                              child: Container(
                                height: 48.h,
                                decoration: BoxDecoration(
                                  border: Border.all(color: const Color(0xFF23A6B7)),
                                  borderRadius: BorderRadius.circular(24.r),
                                ),
                                child: Center(
                                  child: Text(
                                    'Loading time slots...',
                                    style: TextStyle(
                                      color: const Color(0xFF23A6B7),
                                      fontWeight: FontWeight.w500,
                                      fontSize: 12.sp,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        )
                      : _timeSlots.isEmpty
                          ? Row(
                              children: [
                                Expanded(
                                  child: Container(
                                    height: 48.h,
                                    decoration: BoxDecoration(
                                      border: Border.all(color: Colors.grey),
                                      borderRadius: BorderRadius.circular(24.r),
                                    ),
                                    child: Center(
                                      child: Text(
                                        'No time slots available',
                                        style: TextStyle(
                                          color: Colors.grey,
                                          fontWeight: FontWeight.w500,
                                          fontSize: 12.sp,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : Row(
                              children: List.generate(_timeSlots.length, (i) {
                      final selected = selectedTime == i;
                                final timeSlot = _timeSlots[i];
                                final timeText = '${timeSlot['startTime']} - ${timeSlot['endTime']}';
                                
                      return Padding(
                        padding: EdgeInsets.only(right: i == 0 ? gap : 0),
                        child: SizedBox(
                          width: buttonWidth,
                          height: 48.h,
                          child: GestureDetector(
                                      onTap: () => setState(() {
                                        // Toggle selection: if already selected, deselect; if not selected, select
                                        selectedTime = selected ? null : i;
                                      }),
                            child: Container(
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                          color: selected ? const Color(0xFF23A6B7) : Colors.white,
                                border: Border.all(color: const Color(0xFF23A6B7)),
                                borderRadius: BorderRadius.circular(24.r),
                              ),
                              child: Text(
                                          timeText,
                                style: TextStyle(
                                  color: selected ? Colors.white : const Color(0xFF23A6B7),
                                  fontWeight: FontWeight.w500,
                                  fontSize: 12.sp,
                                ),
                                textAlign: TextAlign.center,
                                overflow: TextOverflow.ellipsis,
                                maxLines: 2,
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  );
                },
              ),
              SizedBox(height: 24.h),
              Text('Location', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16.sp)),
              SizedBox(height: 12.h),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
                decoration: BoxDecoration(
                  border: Border.all(color: const Color(0xFF23A6B7)),
                  borderRadius: BorderRadius.circular(20.r),
                ),
                child: Row(
                  children: [
                    Icon(Icons.location_on_outlined, color: Color(0xFF23A6B7)),
                    SizedBox(width: 8.w),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _selectedLocationId,
                        isExpanded: true,
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          hintText: _selectedLocationId != null ? 'Change location' : 'Select a location',
                          hintStyle: TextStyle(color: Colors.black38),
                          isDense: true,
                        ),
                        style: TextStyle(fontSize: 14.sp, color: Colors.black),
                        onChanged: _onLocationChanged,
                        items: _isLoadingLocations
                            ? [
                                DropdownMenuItem<String>(
                                  value: null,
                                  child: Text(
                                    'Loading locations...',
                                    style: TextStyle(color: Colors.grey, fontSize: 14.sp),
                                  ),
                                ),
                              ]
                            : _locations.isEmpty
                                ? [
                                    DropdownMenuItem<String>(
                                      value: null,
                                      child: Text(
                                        'No locations available',
                                        style: TextStyle(color: Colors.grey, fontSize: 14.sp),
                                      ),
                                    ),
                                  ]
                                : [
                                    DropdownMenuItem<String>(
                                      value: null,
                                      child: Text(
                                        _selectedLocationId != null ? 'Change location' : 'Select a location',
                                        style: TextStyle(color: Colors.grey, fontSize: 14.sp),
                                      ),
                                    ),
                                    ..._locations.map<DropdownMenuItem<String>>((location) {
                                      return DropdownMenuItem<String>(
                                        value: location['id'],
                                        child: Text(
                                          '${location['name']} - ${location['address']}',
                                          style: TextStyle(
                                            color: const Color(0xFF23A6B7),
                                            fontSize: 14.sp,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      );
                                    }).toList(),
                  ],
                ),
              ),

                  ],
                ),
              ),
              

              
              // Total Cost Display
              if (_selectedVehicleType != null && _selectedVehicleTypePrice != null) ...[
                SizedBox(height: 16.h),
                Container(
                  padding: EdgeInsets.all(16.w),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    border: Border.all(color: Colors.green.shade200),
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: Column(
                    children: [
                      // Total Cost Header
                      Row(
                        children: [
                          Icon(
                            Icons.calculate,
                            color: Colors.green.shade700,
                            size: 20.w,
                          ),
                          SizedBox(width: 12.w),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Total Cost',
                                  style: TextStyle(
                                    fontSize: 12.sp,
                                    color: Colors.green.shade600,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                Text(
                                  '${_vehicleQuantity} vehicle${_vehicleQuantity > 1 ? 's' : ''} × \$${_selectedVehicleTypePrice!.toStringAsFixed(2)}',
                                  style: TextStyle(
                                    fontSize: 12.sp,
                                    color: Colors.green.shade700,
                                    fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
                        ],
                      ),
                      
                      SizedBox(height: 12.h),
                      
                      // Total Cost Amount
                      Row(
                        children: [
                          SizedBox(width: 32.w), // Align with icon above
                          Expanded(
                            child: Text(
                              '\$${_totalCost.toStringAsFixed(2)}',
                              style: TextStyle(
                                fontSize: 24.sp,
                                color: Colors.green.shade800,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
              
              // Only show Auto Renew section for subscription packages, not for one-time packages
              if (!_isOneTimePackage()) ...[
              SizedBox(height: 24.h),
              Row(
                children: [
                  Text('Enable Auto Renew', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15.sp)),
                  const Spacer(),
                  Transform.scale(
                    scale: 0.75,
                    child: Switch(
                      value: autoRenew,
                      onChanged: (v) => setState(() => autoRenew = v),
                      activeColor: Colors.white,
                      activeTrackColor: Color(0xFFB9FF1A),
                      inactiveThumbColor: Colors.white,
                      inactiveTrackColor: Colors.white24,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ],
              ),
              SizedBox(height: 4.h),
              Text(
                'Auto new is on for your packages your package will be renewed automatically.',
                style: TextStyle(color: Colors.black54, fontSize: 13.sp),
                overflow: TextOverflow.ellipsis,
                maxLines: 2,
              ),
              ],
              SizedBox(height: 32.h),
              SizedBox(
                width: double.infinity,
                height: 48.h,
                child: ElevatedButton(
                  onPressed: () {
                    // Check if a time slot is selected
                    if (selectedTime == null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Please select a cleaning time'),
                          backgroundColor: Colors.red,
                        ),
                      );
                      return;
                    }
                    
                                          if (_userId != null) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (context) => PaymentMethodView(
                            userId: _userId!,
                            startDate: startDate,
                            endDate: endDate,
                            selectedDay: selectedDays.isNotEmpty ? selectedDays.first : selectedDay,
                            selectedDays: selectedDays,
                            selectedDayNames: _convertIndicesToDayNames(selectedDays),
                            selectedTime: selectedTime,
                            selectedTimeSlot: _timeSlots.isNotEmpty && selectedTime != null && selectedTime! < _timeSlots.length 
                                ? _timeSlots[selectedTime!] 
                                : null,
                            location: locationController.text,
                            selectedLocationId: _selectedLocationId,
                            locationData: _selectedLocationId != null ? {
                              'address': _getLocationAddress(_selectedLocationId!),
                              'locationId': _selectedLocationId!,
                              'locationName': _getLocationName(_selectedLocationId!),
                              'selectedAt': FieldValue.serverTimestamp(),
                            } : null,
                            autoRenew: autoRenew,
                            packageName: widget.packageName,
                            packagePrice: widget.packagePrice,
                            packageDescription: widget.packageDescription,
                            packageFeatures: widget.packageFeatures,
                            packageId: widget.packageId,
                            selectedVehicleType: _selectedVehicleType,
                            vehicleQuantity: _vehicleQuantity,
                            totalCost: _totalCost,

                          )),
                        );
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('User not logged in')),
                        );
                      }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Color(0xFFE86B2A),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24.r),
                    ),
                    elevation: 0,
                  ),
                  child: Text('Continue', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16.sp)),
                ),
              ),
              SizedBox(height: 32.h),
            ],
          ),
        ),
      ),
    );
  }

  String _monthName(int month) {
    const months = [
      '', 'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December'
    ];
    return months[month];
  }
}

class _StepperCircle extends StatelessWidget {
  final bool isFilled;
  final double size;
  const _StepperCircle({required this.isFilled, this.size = 22});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: isFilled ? const Color(0xFFE86B2A) : Colors.white,
        border: Border.all(color: const Color(0xFFE86B2A), width: 3.w),
        shape: BoxShape.circle,
      ),
    );
  }
}




