import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'dart:async';
import '../widget/bottom_nav_bar.dart';
import '../widget/cleaner_bottom_nav_bar.dart';
import 'dashboard_view.dart';
import 'cleaner_dashboard_view.dart';
import 'home_view.dart';
import 'job_management.dart';
import 'message_view.dart';
import 'inventory_view.dart';
import 'notification_view.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class LocationView extends StatefulWidget {
  final bool isAdmin;
  const LocationView({super.key, this.isAdmin = false});

  @override
  State<LocationView> createState() => _LocationViewState();
}

class _LocationViewState extends State<LocationView> {

  String? _currentUserId;
  String? _currentUserType;
  
  // Search and selection variables
  final TextEditingController _searchController = TextEditingController();
  String? _selectedLocationId;
  String _searchQuery = '';
  bool _isSearching = false;
  
  // Page size for locations display
  static const int _pageSize = 6; // Show 6 items per page
  
  // Infinite scroll variables
  DocumentSnapshot? _lastDocument;
  bool _hasMoreData = true;
  bool _isLoadingMore = false;
  List<DocumentSnapshot> _allDocuments = [];
  
  // Task location documents for cleaners
  List<Map<String, dynamic>> _taskLocationDocuments = [];
  
  // Auto-refresh variables
  Timer? _refreshTimer;
  static const Duration _refreshInterval = Duration(seconds: 30); // Auto-refresh every 30 seconds
  


  @override
  void initState() {
    super.initState();
    _getCurrentUser();
    
    // Add search listener with debouncing to prevent excessive setState calls
    _searchController.addListener(() {
      final newQuery = _searchController.text.trim();
      if (newQuery != _searchQuery) {
        setState(() {
          _searchQuery = newQuery;
          _isSearching = newQuery.isNotEmpty;
        });
        _resetData();
      }
    });
    
    // Start auto-refresh timer
    _startAutoRefresh();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _stopAutoRefresh();
    super.dispose();
  }

  /// Start auto-refresh timer
  void _startAutoRefresh() {
    _refreshTimer?.cancel();
    _refreshTimer = Timer.periodic(_refreshInterval, (timer) {
      if (mounted) {
        _refreshData();
      }
    });
  }

  /// Stop auto-refresh timer
  void _stopAutoRefresh() {
    _refreshTimer?.cancel();
    _refreshTimer = null;
  }

  /// Refresh data without showing loading indicator
  void _refreshData() {
    if (mounted) {
      // For cleaner locations, the StreamBuilder will automatically refresh
      // For other views, trigger a setState
      if (_currentUserType != 'Cleaner') {
        setState(() {
          // Trigger a subtle refresh by updating timestamp
          // This will cause builders to refresh without flashing
        });
      }
    }
  }

  /// Reset data when search changes
  void _resetData() {
    setState(() {
      _lastDocument = null;
      _hasMoreData = true;
      _allDocuments.clear();
      _taskLocationDocuments.clear();
    });
  }

  /// Load more data for infinite scroll
  Future<void> _loadMoreData() async {
    if (_isLoadingMore || !_hasMoreData) return;
    
    setState(() {
      _isLoadingMore = true;
    });
    
    try {
      if (widget.isAdmin) {
        await _loadAdminLocations();
      } else if (_currentUserType == 'Cleaner') {
        await _loadCleanerAssignments();
      } else {
        await _loadRegularUserLocations();
      }
    } catch (e) {
      print('Error loading more data: $e');
    } finally {
      setState(() {
        _isLoadingMore = false;
      });
    }
  }

  /// Load locations for admin
  Future<void> _loadAdminLocations() async {
    Query query = FirebaseFirestore.instance.collection('locations');
    if (_searchQuery.isNotEmpty) {
      query = query.where('name', isGreaterThanOrEqualTo: _searchQuery)
                   .where('name', isLessThan: _searchQuery + '\uf8ff');
    }
    query = query.orderBy('name', descending: false);
    
    if (_lastDocument != null) {
      query = query.startAfterDocument(_lastDocument!);
    }
    
    final snapshot = await query.limit(_pageSize).get();
    
    if (snapshot.docs.isNotEmpty) {
      setState(() {
        _allDocuments.addAll(snapshot.docs);
        _lastDocument = snapshot.docs.last;
        _hasMoreData = snapshot.docs.length == _pageSize;
      });
    } else {
      setState(() {
        _hasMoreData = false;
      });
    }
  }

  /// Load assignments for cleaner (including task locations)
  Future<void> _loadCleanerAssignments() async {
    print('🔍 Loading cleaner assignments and task locations...');
    
    if (_lastDocument == null) {
      // First load - load both location assignments and task locations
      final List<DocumentSnapshot> locationDocs = [];
      final List<Map<String, dynamic>> taskLocationDocs = [];
      
      // Load location assignments
      await _loadLocationAssignments(locationDocs);
      
      // Load task locations
      await _loadTaskLocations(taskLocationDocs);
      
      // Single setState call to prevent flickering
      if (mounted) {
        setState(() {
          _allDocuments = locationDocs;
          _taskLocationDocuments = taskLocationDocs;
        });
      }
    } else {
      // Subsequent loads - continue with existing pagination
      Query query = FirebaseFirestore.instance
          .collection('location_assignments')
          .where('cleaner_id', isEqualTo: _currentUserId)
          .where('is_active', isEqualTo: true);
      
      if (_searchQuery.isNotEmpty) {
        query = query.where('location_name', isGreaterThanOrEqualTo: _searchQuery)
                     .where('location_name', isLessThan: _searchQuery + '\uf8ff');
      }
      query = query.orderBy('location_name', descending: false);
      
      if (_lastDocument != null) {
        query = query.startAfterDocument(_lastDocument!);
      }
      
      final snapshot = await query.limit(_pageSize).get();
      
      if (snapshot.docs.isNotEmpty) {
        setState(() {
          _allDocuments.addAll(snapshot.docs);
          _lastDocument = snapshot.docs.last;
          _hasMoreData = snapshot.docs.length == _pageSize;
        });
      } else {
        setState(() {
          _hasMoreData = false;
        });
      }
    }
  }

  /// Load location assignments for cleaner
  Future<void> _loadLocationAssignments(List<DocumentSnapshot> locationDocs) async {
    try {
      print('📋 Loading location assignments...');
      
      Query query = FirebaseFirestore.instance
          .collection('location_assignments')
          .where('cleaner_id', isEqualTo: _currentUserId)
          .where('is_active', isEqualTo: true);
      
      if (_searchQuery.isNotEmpty) {
        query = query.where('location_name', isGreaterThanOrEqualTo: _searchQuery)
                     .where('location_name', isLessThan: _searchQuery + '\uf8ff');
      }
      
      final snapshot = await query.get();
      
      if (snapshot.docs.isNotEmpty) {
        locationDocs.addAll(snapshot.docs);
        print('✅ Loaded ${snapshot.docs.length} location assignments');
      }
    } catch (e) {
      print('❌ Error loading location assignments: $e');
    }
  }

  /// Load task locations for cleaner
  Future<void> _loadTaskLocations(List<Map<String, dynamic>> taskLocationDocs) async {
    try {
      print('📦 Loading task locations from subscriptions and bookings...');
      
      // Query subscriptions where cleaner is assigned
      Query subscriptionsQuery = FirebaseFirestore.instance
          .collection('subscriptions')
          .where('cleaner_id', isEqualTo: _currentUserId)
          .where('status', whereIn: ['assigned', 'in_progress', 'scheduled']);
      
      final subscriptionsSnapshot = await subscriptionsQuery.get();
      
      if (subscriptionsSnapshot.docs.isNotEmpty) {
        print('📋 Found ${subscriptionsSnapshot.docs.length} assigned subscriptions');
        
        for (var subscriptionDoc in subscriptionsSnapshot.docs) {
          final subscriptionData = subscriptionDoc.data() as Map<String, dynamic>;
          final locationData = subscriptionData['locationData'] as Map<String, dynamic>?;
          
          if (locationData != null) {
            print('📍 Processing location from subscription: ${subscriptionDoc.id}');
            
            // Store task location data
            final taskLocationData = {
              'source': 'task_subscription',
              'subscription_id': subscriptionDoc.id,
              'location_name': locationData['locationName'] ?? 'Unknown Location',
              'location_address': locationData['address'] ?? 'No address available',
              'status': 'task_active',
              'assigned_at': subscriptionData['assignedAt'],
              'package_name': subscriptionData['packageName'] ?? 'Unknown Package',
              'task_type': 'subscription',
            };
            
            // Add to the provided list
            taskLocationDocs.add(taskLocationData);
          }
        }
        
        print('✅ Loaded ${subscriptionsSnapshot.docs.length} task locations from subscriptions');
      }
      
      // Also query bookings where cleaner is assigned
      Query bookingsQuery = FirebaseFirestore.instance
          .collection('bookings')
          .where('cleaner_id', isEqualTo: _currentUserId)
          .where('status', whereIn: ['assigned', 'in_progress', 'scheduled']);
      
      final bookingsSnapshot = await bookingsQuery.get();
      
      if (bookingsSnapshot.docs.isNotEmpty) {
        print('📋 Found ${bookingsSnapshot.docs.length} assigned bookings');
        
        for (var bookingDoc in bookingsSnapshot.docs) {
          final bookingData = bookingDoc.data() as Map<String, dynamic>;
          final locationData = bookingData['locationData'] as Map<String, dynamic>?;
          
          if (locationData != null) {
            print('📍 Processing location from booking: ${bookingDoc.id}');
            
            // Store task location data
            final taskLocationData = {
              'source': 'task_booking',
              'booking_id': bookingDoc.id,
              'location_name': locationData['locationName'] ?? 'Unknown Location',
              'location_address': locationData['address'] ?? 'No address available',
              'status': 'task_active',
              'assigned_at': bookingData['assignedAt'],
              'package_name': bookingData['packageName'] ?? 'Unknown Package',
              'task_type': 'booking',
            };
            
            // Add to the provided list
            taskLocationDocs.add(taskLocationData);
          }
        }
        
        print('✅ Loaded ${bookingsSnapshot.docs.length} task locations from bookings');
      }
      
    } catch (e) {
      print('❌ Error loading task locations: $e');
    }
  }



  /// Get real-time stream of cleaner locations (assignments + tasks)
  Stream<List<Map<String, dynamic>>> _getCleanerLocationsStream() {
    if (_currentUserId == null) {
      return Stream.value([]);
    }

    return Stream.periodic(Duration(seconds: 5), (i) => i).asyncMap((_) async {
      try {
        print('🔄 Refreshing cleaner locations...');
        
        final List<Map<String, dynamic>> allItems = [];
        
        // Load location assignments
        final locationAssignments = await _getLocationAssignments();
        allItems.addAll(locationAssignments);
        
        // Load task locations
        final taskLocations = await _getTaskLocations();
        allItems.addAll(taskLocations);
        
        // Apply search filter
        final filteredItems = allItems.where((item) {
          if (_searchQuery.isEmpty) return true;
          final locationName = item['location_name']?.toString().toLowerCase() ?? '';
          return locationName.contains(_searchQuery.toLowerCase());
        }).toList();
        
        // Sort by assignment date
        filteredItems.sort((a, b) {
          final aAssignedAt = a['assigned_at'];
          final bAssignedAt = b['assigned_at'];
          
          if (aAssignedAt == null && bAssignedAt == null) return 0;
          if (aAssignedAt == null) return 1;
          if (bAssignedAt == null) return -1;
          
          // Handle both Timestamp and DateTime
          DateTime aDate, bDate;
          if (aAssignedAt is Timestamp) {
            aDate = aAssignedAt.toDate();
          } else if (aAssignedAt is DateTime) {
            aDate = aAssignedAt;
          } else {
            return 1;
          }
          
          if (bAssignedAt is Timestamp) {
            bDate = bAssignedAt.toDate();
          } else if (bAssignedAt is DateTime) {
            bDate = bAssignedAt;
          } else {
            return -1;
          }
          
          return bDate.compareTo(aDate); // Newest first
        });
        
        print('✅ Loaded ${filteredItems.length} total locations');
        return filteredItems;
        
      } catch (e) {
        print('❌ Error in cleaner locations stream: $e');
        return <Map<String, dynamic>>[];
      }
    }).distinct();
  }

  /// Get location assignments for cleaner
  Future<List<Map<String, dynamic>>> _getLocationAssignments() async {
    try {
      Query query = FirebaseFirestore.instance
          .collection('location_assignments')
          .where('cleaner_id', isEqualTo: _currentUserId)
          .where('is_active', isEqualTo: true);
      
      final snapshot = await query.get();
      
      return snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        return {
          ...data,
          'source': 'location_assignment',
          'document_id': doc.id,
        };
      }).toList();
    } catch (e) {
      print('❌ Error getting location assignments: $e');
      return [];
    }
  }

  /// Get task locations for cleaner
  Future<List<Map<String, dynamic>>> _getTaskLocations() async {
    try {
      final List<Map<String, dynamic>> taskLocations = [];
      
      // Query subscriptions where cleaner is assigned
      final subscriptionsSnapshot = await FirebaseFirestore.instance
          .collection('subscriptions')
          .where('cleaner_id', isEqualTo: _currentUserId)
          .where('status', whereIn: ['assigned', 'in_progress', 'scheduled'])
          .get();
      
      for (var subscriptionDoc in subscriptionsSnapshot.docs) {
        final subscriptionData = subscriptionDoc.data();
        final locationData = subscriptionData['locationData'] as Map<String, dynamic>?;
        
        if (locationData != null) {
          taskLocations.add({
            'source': 'task_subscription',
            'subscription_id': subscriptionDoc.id,
            'location_name': locationData['locationName'] ?? 'Unknown Location',
            'location_address': locationData['address'] ?? 'No address available',
            'status': 'task_active',
            'assigned_at': subscriptionData['assignedAt'],
            'package_name': subscriptionData['packageName'] ?? 'Unknown Package',
            'task_type': 'subscription',
          });
        }
      }
      
      // Query bookings where cleaner is assigned
      final bookingsSnapshot = await FirebaseFirestore.instance
          .collection('bookings')
          .where('cleaner_id', isEqualTo: _currentUserId)
          .where('status', whereIn: ['assigned', 'in_progress', 'scheduled'])
          .get();
      
      for (var bookingDoc in bookingsSnapshot.docs) {
        final bookingData = bookingDoc.data();
        final locationData = bookingData['locationData'] as Map<String, dynamic>?;
        
        if (locationData != null) {
          taskLocations.add({
            'source': 'task_booking',
            'booking_id': bookingDoc.id,
            'location_name': locationData['locationName'] ?? 'Unknown Location',
            'location_address': locationData['address'] ?? 'No address available',
            'status': 'task_active',
            'assigned_at': bookingData['assignedAt'],
            'package_name': bookingData['packageName'] ?? 'Unknown Package',
            'task_type': 'booking',
          });
        }
      }
      
      return taskLocations;
    } catch (e) {
      print('❌ Error getting task locations: $e');
      return [];
    }
  }

  /// Load locations for regular users
  Future<void> _loadRegularUserLocations() async {
    Query query = FirebaseFirestore.instance.collection('locations');
    if (_searchQuery.isNotEmpty) {
      query = query.where('name', isGreaterThanOrEqualTo: _searchQuery)
                   .where('name', isLessThan: _searchQuery + '\uf8ff');
    }
    query = query.orderBy('name', descending: false);
    
    if (_lastDocument != null) {
      query = query.startAfterDocument(_lastDocument!);
    }
    
    final snapshot = await query.limit(_pageSize).get();
    
    if (snapshot.docs.isNotEmpty) {
      setState(() {
        _allDocuments.addAll(snapshot.docs);
        _lastDocument = snapshot.docs.last;
        _hasMoreData = snapshot.docs.length == _pageSize;
      });
    } else {
      setState(() {
        _hasMoreData = false;
      });
    }
  }

  /// Check if more data should be loaded
  void _onScroll(ScrollController scrollController) {
    if (scrollController.position.pixels >= scrollController.position.maxScrollExtent - 200) {
      _loadMoreData();
    }
  }

  /// Handle location selection
  void _onLocationSelected(String locationId, String locationName, String address) async {
    // If same location is already selected, deselect it
    if (_selectedLocationId == locationId) {
      await _clearLocationSelection();
      return;
    }
    
    setState(() {
      _selectedLocationId = locationId;
    });
    
    try {
      // Save selected location to user's Firestore document
      if (_currentUserId != null) {
        print('📍 Saving location selection to user document...');
        print('   - User ID: $_currentUserId');
        print('   - Location ID: $locationId');
        print('   - Location Name: $locationName');
        print('   - Address: $address');
        
        await FirebaseFirestore.instance
            .collection('users')
            .doc(_currentUserId)
            .update({
              'location': {
                'locationId': locationId,
                'locationName': locationName,
                'address': address,
                'selectedAt': FieldValue.serverTimestamp(),
              },
              'updatedAt': FieldValue.serverTimestamp(),
            });
        
        print('✅ Location data saved successfully to user document');
        
        // Show success confirmation
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Location saved: $locationName'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
            action: SnackBarAction(
              label: 'Confirm',
              textColor: Colors.white,
              onPressed: () {
                // Navigate back with selected location
                Navigator.pop(context, {
                  'locationId': locationId,
                  'locationName': locationName,
                  'address': address,
                });
              },
            ),
          ),
        );
      } else {
        print('❌ Cannot save location - no current user ID');
        // Show error message
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: User not authenticated'),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      print('❌ Error saving location to user document: $e');
      // Show error message
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error saving location: $e'),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  /// Clear location selection
  Future<void> _clearLocationSelection() async {
    try {
      if (_currentUserId != null) {
        print('🗑️ Clearing location selection...');
        
        await FirebaseFirestore.instance
            .collection('users')
            .doc(_currentUserId)
            .update({
              'location': FieldValue.delete(),
              'updatedAt': FieldValue.serverTimestamp(),
            });
        
        setState(() {
          _selectedLocationId = null;
        });
        
        print('✅ Location selection cleared successfully');
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Location selection cleared'),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      print('❌ Error clearing location selection: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error clearing location: $e'),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  /// Get status color based on status and source
  Color _getStatusColor(String status, String source) {
    if (source == 'task_subscription' || source == 'task_booking') {
      return Colors.purple; // Purple for task locations
    }
    
    switch (status.toLowerCase()) {
      case 'active':
      case 'task_active':
        return Colors.green;
      case 'assigned':
      case 'scheduled':
        return Colors.blue;
      case 'in_progress':
        return Colors.orange;
      case 'completed':
        return Colors.green;
      default:
        return Colors.orange;
    }
  }

  /// Get location details for display
  Map<String, String> _getLocationDetails(String locationId) {
    // This would typically fetch from a cached list or make a Firestore call
    // For now, return empty details - you can enhance this based on your needs
    return {
      'name': 'Selected Location',
      'address': 'Address not available',
    };
  }







  /// Get current user information
  Future<void> _getCurrentUser() async {
    try {
      print('🔍 === GETTING CURRENT USER ===');
      final user = FirebaseAuth.instance.currentUser;
      print('👤 Firebase Auth User: ${user?.uid ?? 'null'}');
      
      if (user != null) {
        // Get user type from Firestore
        print('📊 Fetching user data from Firestore...');
        final userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();
        
        String? userType;
        if (userDoc.exists) {
          final userData = userDoc.data();
          userType = userData?['userType'] ?? 'user';
          print('✅ User data retrieved:');
          print('   - User Type: $userType');
          print('   - Full Name: ${userData?['fullName'] ?? 'N/A'}');
          print('   - Email: ${userData?['email'] ?? 'N/A'}');
        } else {
          print('❌ User document does not exist in Firestore');
          userType = 'user'; // Default fallback
        }
        
        // Batch all setState calls to prevent flashing
        if (mounted) {
          setState(() {
            _currentUserId = user.uid;
            _currentUserType = userType;
          });
        }
        
        // Load user's previously selected location
        await _loadUserLocation();
      } else {
        print('❌ No authenticated user found');
      }
    } catch (e) {
      print('❌ Error getting current user: $e');
    }
  }

  /// Load user's previously selected location
  Future<void> _loadUserLocation() async {
    try {
      if (_currentUserId != null) {
        print('📍 Loading user\'s previously selected location...');
        
        final userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(_currentUserId)
            .get();
        
        if (userDoc.exists) {
          final userData = userDoc.data();
          final locationData = userData?['location'] as Map<String, dynamic>?;
          
          if (locationData != null) {
            final locationId = locationData['locationId'] as String?;
            if (locationId != null && mounted) {
              setState(() {
                _selectedLocationId = locationId;
              });
              print('✅ Loaded user\'s selected location: $locationId');
              print('   - Location Name: ${locationData['locationName']}');
              print('   - Address: ${locationData['address']}');
            }
          } else {
            print('ℹ️ No previously selected location found');
          }
        }
      }
    } catch (e) {
      print('❌ Error loading user location: $e');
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
                border: Border.all(color: Color(0xFFE86B2A), width: 1.5.w),
                color: Colors.white,
              ),
              child: Center(
                child: Icon(Icons.arrow_back_ios_new_rounded, color: Color(0xFFE86B2A), size: 22.sp),
              ),
            ),
          ),
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.isAdmin 
                ? 'All Locations' 
                : _currentUserType == 'Cleaner' 
                  ? 'My Assigned Locations'
                  : 'Available Locations', 
              style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 22.sp)
            ),
            SizedBox(width: 8.w),
            // Auto-refresh indicator
            Container(
              width: 8.w,
              height: 8.w,
              decoration: BoxDecoration(
                color: Color(0xFFE86B2A),
                shape: BoxShape.circle,
              ),
            ),
          ],
        ),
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
      body: Column(
        children: [
          // Search Bar
          Container(
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 4,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Row(
                    children: [
                      Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(25.r),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: 'Search locations...',
                        prefixIcon: Icon(Icons.search, color: Colors.grey.shade600),
                        suffixIcon: _isSearching
                            ? IconButton(
                                icon: Icon(Icons.clear, color: Colors.grey.shade600),
                                onPressed: () {
                                  _searchController.clear();
                                },
                              )
                            : null,
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
                      ),
                    ),
                  ),
                ),

              ],
            ),
          ),
          // Locations List with Pull-to-Refresh
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                _resetData();
                // Small delay to show refresh indicator
                await Future.delayed(Duration(milliseconds: 500));
              },
              child: _buildLocationsList(),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _currentUserType == 'Cleaner' 
        ? Container(
            margin: EdgeInsets.only(left: 19.w, right: 19.w, bottom: 8.h),
            child: CleanerBottomNavBar(
              selectedIndex: 4, // Show Profile as selected since Location is accessed from Profile
              onItemTapped: (index) {
                if (index == 0) {
                  // Home/Dashboard for cleaner
                    Navigator.pushReplacement(
                      context,
                    MaterialPageRoute(builder: (context) => CleanerDashboardView(selectedIndex: 0)),
                    );
                } else if (index == 1) {
                  // Jobs
                    Navigator.pushReplacement(
                      context,
                    MaterialPageRoute(builder: (context) => CleanerDashboardView(selectedIndex: 1)),
                    );
                } else if (index == 1) {
                  // Messages
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (context) => CleanerDashboardView(selectedIndex: 2)),
                  );
                } else if (index == 3) {
                  // Inventory
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (context) => CleanerDashboardView(selectedIndex: 3)),
                  );
                } else if (index == 4) {
                  // Profile
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (context) => CleanerDashboardView(selectedIndex: 4)),
                  );
                }
              },
            ),
          )
        : Container(
            margin: EdgeInsets.only(left: 19.w, right: 19.w, bottom: 8.h),
            child: BottomNavBar(
              selectedIndex: 3, // Show Profile as selected since Location is accessed from Profile
              onItemTapped: (index) {
                if (index == 0) {
                  // Home for regular users
                  Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(builder: (context) => const HomeView(isAdmin: false)),
                    (route) => false,
                  );
                } else if (index == 1) {
                  // Messages
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (context) => MessageView(isAdmin: false)),
                  );
                } else if (index == 2) {
                  // Notifications
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => NotificationView(isAdmin: false)),
                  );
                } else if (index == 3) {
                  // Profile - already on profile section
                }
              },
            ),
          ),
    );
  }

  Widget _buildLocationsList() {
    print('🔍 === BUILDING LOCATIONS LIST ===');
    print('👷 Current User ID: $_currentUserId');
    print('👷 User Type: $_currentUserType');
    print('👑 Is Admin: ${widget.isAdmin}');
    
    if (_currentUserId == null) {
      print('❌ Current user ID is null - showing loading indicator');
                return Center(child: CircularProgressIndicator());
              }

    if (widget.isAdmin) {
      print('👑 Building admin locations list');
      // Admin sees all locations
      return _buildAllLocationsList();
    } else if (_currentUserType == 'Cleaner') {
      print('👷 Building cleaner assigned locations list');
      // Cleaner sees only assigned locations
      return _buildAssignedLocationsList();
    } else {
      print('👤 Building regular user locations list');
      // Regular users see a different view
      return _buildRegularUserLocationsList();
    }
  }

  /// Build list of all locations (for admin)
  Widget _buildAllLocationsList() {
    return FutureBuilder<void>(
      future: _loadMoreData(),
      builder: (context, snapshot) {
        if (_allDocuments.isEmpty && snapshot.connectionState == ConnectionState.waiting) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircularProgressIndicator(color: Color(0xFFE86B2A)),
                SizedBox(height: 16.h),
                Text('Loading locations...', style: TextStyle(fontSize: 16.sp, color: Colors.grey.shade600)),
              ],
            ),
          );
        }
        
        if (_allDocuments.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.location_off, size: 64.w, color: Colors.grey),
                SizedBox(height: 16.h),
                Text('No Locations Found', style: TextStyle(fontSize: 18.sp, color: Colors.grey)),
                SizedBox(height: 8.h),
                Text(_searchQuery.isNotEmpty 
                  ? 'No locations match your search'
                  : 'No locations have been added yet', 
                  style: TextStyle(fontSize: 14.sp, color: Colors.grey.shade500)),
              ],
            ),
          );
        }
        
        return Column(
          children: [
            // Results count
            if (_searchQuery.isNotEmpty)
              Container(
                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                child: Row(
                  children: [
                    Icon(Icons.search, size: 16.w, color: Colors.grey.shade600),
                    SizedBox(width: 8.w),
                    Text(
                      '${_allDocuments.length} location${_allDocuments.length == 1 ? '' : 's'} found',
                      style: TextStyle(fontSize: 12.sp, color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
            
            // Locations list with infinite scroll
            Expanded(
              child: NotificationListener<ScrollNotification>(
                onNotification: (ScrollNotification scrollInfo) {
                  if (scrollInfo.metrics.pixels >= scrollInfo.metrics.maxScrollExtent - 200) {
                    _loadMoreData();
                  }
                  return false;
                },
                child: ListView.separated(
                  padding: EdgeInsets.only(top: 8.h, left: 24.w, right: 24.w, bottom: 16.h),
                  itemCount: _allDocuments.length + (_hasMoreData ? 1 : 0),
                separatorBuilder: (_, __) => SizedBox(height: 16.h),
                itemBuilder: (context, index) {
                    if (index == _allDocuments.length) {
                      // Loading indicator at bottom
                      return Container(
                        padding: EdgeInsets.all(16.w),
                        child: Center(
                          child: _isLoadingMore
                              ? CircularProgressIndicator(color: Color(0xFFE86B2A))
                              : SizedBox.shrink(),
                        ),
                      );
                    }
                    
                    final data = _allDocuments[index].data() as Map<String, dynamic>?;
                  final name = data?['name'] ?? 'No Name';
                  final address = data?['address'] ?? '';
                    final assignedCleanerName = data?['assigned_cleaner_name'] ?? 'Unassigned';
                    
                    return Container(
                      padding: EdgeInsets.all(16.w),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12.r),
                        border: Border.all(color: Color(0xFFE86B2A).withOpacity(0.3)),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.1),
                            blurRadius: 4,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                                Text(
                                  name, 
                                  style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold, color: Color(0xFFE86B2A))
                                ),
                                if (address.isNotEmpty) ...[
                                  SizedBox(height: 4.h),
                                  Text(
                                    address, 
                                    style: TextStyle(fontSize: 13.sp, color: Colors.grey.shade600)
                                  ),
                                ],
                                SizedBox(height: 4.h),
                                Text(
                                  'Assigned to: $assignedCleanerName',
                                  style: TextStyle(fontSize: 12.sp, color: Colors.blue.shade600, fontWeight: FontWeight.w500),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.admin_panel_settings,
                            color: Color(0xFFE86B2A),
                            size: 24.w,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
                      ),
                    ],
                  );
                },
    );
  }

  /// Build list of assigned locations (for cleaner)
  Widget _buildAssignedLocationsList() {
    if (_currentUserType != 'Cleaner') {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.location_off, size: 64.w, color: Colors.grey),
            SizedBox(height: 16.h),
            Text('Access Restricted', style: TextStyle(fontSize: 18.sp, color: Colors.grey)),
            SizedBox(height: 8.h),
            Text('Only cleaners can view assigned locations', style: TextStyle(fontSize: 14.sp, color: Colors.grey.shade500)),
          ],
        ),
      );
    }

    print('🔍 === CLEANER LOCATION QUERY ===');
    print('👷 Current User ID: $_currentUserId');
    print('👷 User Type: $_currentUserType');
    print('📊 Fetching assigned locations...');

    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _getCleanerLocationsStream(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircularProgressIndicator(color: Color(0xFFE86B2A)),
                SizedBox(height: 16.h),
                Text('Loading assigned locations...', style: TextStyle(fontSize: 16.sp, color: Colors.grey.shade600)),
              ],
            ),
          );
        }

        if (snapshot.hasError) {
          print('❌ Error in stream: ${snapshot.error}');
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.error_outline, size: 64.w, color: Colors.red),
                SizedBox(height: 16.h),
                Text('Error Loading Locations', style: TextStyle(fontSize: 18.sp, color: Colors.red)),
                SizedBox(height: 8.h),
                Text('Please try again later', style: TextStyle(fontSize: 14.sp, color: Colors.grey.shade500)),
              ],
            ),
          );
        }

        final allItems = snapshot.data ?? [];
        
        if (allItems.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.location_off, size: 64.w, color: Colors.grey),
                SizedBox(height: 16.h),
                Text('No Locations Found', style: TextStyle(fontSize: 18.sp, color: Colors.grey)),
                SizedBox(height: 8.h),
                Text(_searchQuery.isNotEmpty 
                  ? 'No assigned locations match your search'
                  : 'You haven\'t been assigned to any locations yet', 
                  style: TextStyle(fontSize: 14.sp, color: Colors.grey.shade500)),
              ],
            ),
          );
        }
        
        return Column(
          children: [
            // Results count
            if (_searchQuery.isNotEmpty)
              Container(
                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                child: Row(
                  children: [
                    Icon(Icons.search, size: 16.w, color: Colors.grey.shade600),
                    SizedBox(width: 8.w),
                    Text(
                      '${allItems.length} assigned location${allItems.length == 1 ? '' : 's'} found',
                      style: TextStyle(fontSize: 12.sp, color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
            
            // Locations list
            Expanded(
              child: ListView.separated(
                padding: EdgeInsets.only(top: 8.h, left: 24.w, right: 24.w, bottom: 16.h),
                itemCount: allItems.length,
                separatorBuilder: (_, __) => SizedBox(height: 16.h),
                itemBuilder: (context, index) {
                  final data = allItems[index];
                  final source = data['source'] ?? 'unknown';
                  final locationName = data['location_name'] ?? 'Unknown Location';
                  final locationAddress = data['location_address'] ?? 'No address available';
                  final status = data['status'] ?? 'Unknown';
                  final assignedAt = data['assigned_at'];
                  final packageName = data['package_name'];
                  final taskType = data['task_type'];
                  
                  return Container(
                    padding: EdgeInsets.all(16.w),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12.r),
                      border: Border.all(
                        color: source == 'task_subscription' || source == 'task_booking' 
                          ? Colors.purple.withOpacity(0.3) 
                          : Color(0xFFE86B2A).withOpacity(0.3)
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          blurRadius: 4,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        // Status indicator
                        Container(
                          width: 12.w,
                          height: 12.w,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _getStatusColor(status, source),
                          ),
                        ),
                        
                        SizedBox(width: 16.w),
                        
                        // Location details
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    locationName, 
                                    style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold, color: Color(0xFFE86B2A))
                                  ),
                                  SizedBox(width: 8.w),
                                  if (source == 'task_subscription' || source == 'task_booking')
                                    Container(
                                      padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                                      decoration: BoxDecoration(
                                        color: Colors.purple.withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(8.r),
                                      ),
                                      child: Text(
                                        'TASK',
                                        style: TextStyle(
                                          fontSize: 8.sp,
                                          color: Colors.purple,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              if (locationAddress.isNotEmpty) ...[
                                SizedBox(height: 4.h),
                                Text(
                                  locationAddress, 
                                  style: TextStyle(fontSize: 13.sp, color: Colors.grey.shade600)
                                ),
                              ],
                              if (taskType != null && packageName != null) ...[
                                SizedBox(height: 4.h),
                                Row(
                                  children: [
                                    Icon(
                                      taskType == 'subscription' ? Icons.repeat : Icons.cleaning_services,
                                      color: Colors.blue.shade600,
                                      size: 12.w,
                                    ),
                                    SizedBox(width: 4.w),
                                    Expanded(
                                      child: Text(
                                        '$taskType: $packageName',
                                        style: TextStyle(
                                          fontSize: 11.sp, 
                                          color: Colors.blue.shade600, 
                                          fontWeight: FontWeight.w500
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ] else ...[
                                SizedBox(height: 4.h),
                                Row(
                                  children: [
                                    Icon(
                                      Icons.work,
                                      color: Colors.blue.shade600,
                                      size: 12.w,
                                    ),
                                    SizedBox(width: 4.w),
                                    Text(
                                      'Status: $status',
                                      style: TextStyle(
                                        fontSize: 11.sp, 
                                        color: Colors.blue.shade600, 
                                        fontWeight: FontWeight.w500
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                        
                        // Assignment info
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Icon(
                              source == 'task_subscription' || source == 'task_booking'
                                ? Icons.task_alt
                                : Icons.assignment_ind,
                              color: source == 'task_subscription' || source == 'task_booking'
                                ? Colors.purple
                                : Color(0xFFE86B2A),
                              size: 20.w,
                            ),
                            if (assignedAt != null) ...[
                              SizedBox(height: 4.h),
                              Text(
                                source == 'task_subscription' || source == 'task_booking' ? 'Task' : 'Assigned',
                                style: TextStyle(fontSize: 10.sp, color: Colors.grey.shade500),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
              );
            },
          ),
            ),
          ],
        );
      },
    );
  }

  /// Build list for regular users (showing available locations)
  Widget _buildRegularUserLocationsList() {
    return FutureBuilder<void>(
      future: _loadMoreData(),
      builder: (context, snapshot) {
        if (_allDocuments.isEmpty && snapshot.connectionState == ConnectionState.waiting) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircularProgressIndicator(color: Color(0xFFE86B2A)),
                SizedBox(height: 16.h),
                Text('Loading locations...', style: TextStyle(fontSize: 16.sp, color: Colors.grey.shade600)),
              ],
            ),
          );
        }
        
        if (_allDocuments.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.location_off, size: 64.w, color: Colors.grey),
                SizedBox(height: 16.h),
                Text('No Locations Found', style: TextStyle(fontSize: 18.sp, color: Colors.grey)),
                SizedBox(height: 8.h),
                Text(_searchQuery.isNotEmpty 
                  ? 'No locations match your search'
                  : 'No locations have been added yet', 
                  style: TextStyle(fontSize: 14.sp, color: Colors.grey.shade500)),
        ],
      ),
    );
        }
        
        return Column(
          children: [
            // Results count
            if (_searchQuery.isNotEmpty)
              Container(
                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                child: Row(
                  children: [
                    Icon(Icons.search, size: 16.w, color: Colors.grey.shade600),
                    SizedBox(width: 8.w),
                    Text(
                      '${_allDocuments.length} location${_allDocuments.length == 1 ? '' : 's'} found',
                      style: TextStyle(fontSize: 12.sp, color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
            
            // Locations list with infinite scroll
            Expanded(
              child: NotificationListener<ScrollNotification>(
                onNotification: (ScrollNotification scrollInfo) {
                  if (scrollInfo.metrics.pixels >= scrollInfo.metrics.maxScrollExtent - 200) {
                    _loadMoreData();
                  }
                  return false;
                },
                child: ListView.separated(
                  padding: EdgeInsets.only(top: 8.h, left: 24.w, right: 24.w, bottom: 16.h),
                  itemCount: _allDocuments.length + (_hasMoreData ? 1 : 0),
                  separatorBuilder: (_, __) => SizedBox(height: 16.h),
                  itemBuilder: (context, index) {
                    if (index == _allDocuments.length) {
                      // Loading indicator at bottom
                      return Container(
                        padding: EdgeInsets.all(16.w),
                        child: Center(
                          child: _isLoadingMore
                              ? CircularProgressIndicator(color: Color(0xFFE86B2A))
                              : SizedBox.shrink(),
                        ),
                      );
                    }
                    
                    final data = _allDocuments[index].data() as Map<String, dynamic>?;
                    final locationId = _allDocuments[index].id;
                    final name = data?['name'] ?? 'Unknown Location';
                    final address = data?['address'] ?? 'No address available';
                    final isSelected = _selectedLocationId == locationId;
                    
                    return GestureDetector(
                      onTap: () => _onLocationSelected(locationId, name, address),
                      child: Container(
                        padding: EdgeInsets.all(16.w),
                        decoration: BoxDecoration(
                          color: isSelected ? Color(0xFFE86B2A).withOpacity(0.1) : Colors.white,
                          borderRadius: BorderRadius.circular(12.r),
                          border: Border.all(
                            color: isSelected ? Color(0xFFE86B2A) : Color(0xFFE86B2A).withOpacity(0.3),
                            width: isSelected ? 2.w : 1.w,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.1),
                              blurRadius: 4,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            // Selection indicator
                            Container(
                              width: 20.w,
                              height: 20.w,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isSelected ? Color(0xFFE86B2A) : Colors.transparent,
                                border: Border.all(
                                  color: isSelected ? Color(0xFFE86B2A) : Colors.grey.shade400,
                                  width: 2.w,
                                ),
                              ),
                              child: isSelected
                                  ? Icon(Icons.check, color: Colors.white, size: 14.w)
                                  : null,
                            ),
                            
                            SizedBox(width: 16.w),
                            
                            // Location details
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name, 
                                    style: TextStyle(
                                      fontSize: 16.sp, 
                                      fontWeight: FontWeight.bold, 
                                      color: isSelected ? Color(0xFFE86B2A) : Colors.black
                                    )
                                  ),
                                  if (address.isNotEmpty) ...[
                                    SizedBox(height: 4.h),
                                    Text(
                                      address, 
                                      style: TextStyle(fontSize: 13.sp, color: Colors.grey.shade600)
                                    ),
                                  ],
                                  SizedBox(height: 4.h),
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.location_on,
                                        color: isSelected ? Color(0xFFE86B2A) : Colors.grey.shade400,
                                        size: 12.w,
                                      ),
                                      SizedBox(width: 4.w),
                                      Text(
                                        isSelected ? 'Selected' : 'Available for booking',
                                        style: TextStyle(
                                          fontSize: 11.sp, 
                                          color: isSelected ? Color(0xFFE86B2A) : Colors.green.shade600, 
                                          fontWeight: FontWeight.w500
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            
                            // Selection arrow
                            Icon(
                              Icons.chevron_right,
                              color: isSelected ? Color(0xFFE86B2A) : Colors.grey.shade400,
                              size: 20.w,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        );
      },
    );
  }





  /// Format timestamp to readable date
  String _formatDate(Timestamp timestamp) {
    final date = timestamp.toDate();
    return '${date.day}/${date.month}/${date.year}';
  }
}
