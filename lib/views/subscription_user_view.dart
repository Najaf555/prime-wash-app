import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/payment_service.dart';

class SubscriptionUserView extends StatefulWidget {
  const SubscriptionUserView({super.key});

  @override
  State<SubscriptionUserView> createState() => _SubscriptionUserViewState();
}

class _SubscriptionUserViewState extends State<SubscriptionUserView> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  String _searchQuery = '';
  String _selectedFilter = 'All'; // All, Active, Paused, Cancelled

  final List<String> _filterOptions = ['All', 'Active', 'Paused', 'Cancelled'];
  
  // Pagination variables
  List<Map<String, dynamic>> _allSubscriptions = [];
  List<Map<String, dynamic>> _displayedSubscriptions = [];
  bool _isLoadingMore = false;
  bool _hasMoreData = true;
  static const int _pageSize = 10;
  
  // Loading state for subscription operations
  bool _isManagingSubscription = false;
  
  // Cache for user data to prevent repeated Firestore calls
  final Map<String, Map<String, dynamic>> _userDataCache = {};
  bool _isInitialDataLoaded = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
      _loadMoreData();
    }
  }

  void _loadMoreData() {
    if (!_isLoadingMore && _hasMoreData) {
      setState(() {
        _isLoadingMore = true;
      });

      // Simulate loading delay
      Future.delayed(Duration(milliseconds: 500), () {
        if (mounted) {
          // Get the current filtered data
          final filteredData = _getFilteredData();
          final currentLength = _displayedSubscriptions.length;
          final nextItems = filteredData.skip(currentLength).take(_pageSize).toList();
          
          setState(() {
            _displayedSubscriptions.addAll(nextItems);
            _isLoadingMore = false;
            _hasMoreData = _displayedSubscriptions.length < filteredData.length;
          });
        }
      });
    }
  }

  /// Gets the filtered data based on current search and status filters
  List<Map<String, dynamic>> _getFilteredData() {
    if (_allSubscriptions.isEmpty) return [];
    
    return _allSubscriptions.where((subscription) {
      final userName = subscription['userName']?.toString().toLowerCase() ?? '';
      final userEmail = subscription['userEmail']?.toString().toLowerCase() ?? '';
      final subscriptionStatus = subscription['status']?.toString().toLowerCase() ?? '';
      
      // Apply search filter
      bool matchesSearch = _searchQuery.isEmpty ||
          userName.contains(_searchQuery.toLowerCase()) ||
          userEmail.contains(_searchQuery.toLowerCase());
      
      // Apply status filter
      bool matchesStatus = _selectedFilter == 'All' ||
          subscriptionStatus == _selectedFilter.toLowerCase();
      
      return matchesSearch && matchesStatus;
    }).toList();
  }

  void _applyFilters() {
    // Get the original data from the stream
    if (_allSubscriptions.isEmpty) return;
    
    final filteredSubscriptions = _getFilteredData();

    setState(() {
      _displayedSubscriptions = filteredSubscriptions.take(_pageSize).toList();
      _hasMoreData = filteredSubscriptions.length > _pageSize;
    });
  }

  void _onSearchChanged(String query) {
    setState(() {
      _searchQuery = query;
    });
    // Debounce the filter application to prevent excessive filtering during typing
    Future.delayed(Duration(milliseconds: 300), () {
      if (mounted && _searchQuery == query) {
        _applyFilters();
      }
    });
  }

  void _onFilterChanged(String? newFilter) {
    if (newFilter != null && newFilter != _selectedFilter) {
      setState(() {
        _selectedFilter = newFilter;
      });
      _applyFilters();
    }
  }

  /// Fetches user data for subscriptions with caching to prevent repeated calls
  Future<List<Map<String, dynamic>>> _getSubscriptionsWithUserData(List<QueryDocumentSnapshot> subscriptionDocs) async {
    // If we already have the data and no new subscriptions, return cached data
    if (_isInitialDataLoaded && _allSubscriptions.isNotEmpty && subscriptionDocs.length == _allSubscriptions.length) {
      return _allSubscriptions;
    }

    List<Map<String, dynamic>> subscriptionsWithUserData = [];
    Set<String> userIdsToFetch = {};

    // First pass: collect all unique user IDs and check cache
    for (QueryDocumentSnapshot subscriptionDoc in subscriptionDocs) {
      try {
        final subscriptionData = subscriptionDoc.data() as Map<String, dynamic>;
        final userId = subscriptionData['userId'] ?? subscriptionData['user_id'] ?? '';

        if (userId.isNotEmpty && !_userDataCache.containsKey(userId)) {
          userIdsToFetch.add(userId);
        }
      } catch (e) {
        print('Error processing subscription data: $e');
      }
    }

    // Batch fetch user data for uncached users
    if (userIdsToFetch.isNotEmpty) {
      try {
        final userDocs = await Future.wait(
          userIdsToFetch.map((userId) => 
            FirebaseFirestore.instance.collection('users').doc(userId).get()
          )
        );

        // Cache the fetched user data
        for (int i = 0; i < userIdsToFetch.length; i++) {
          final userId = userIdsToFetch.elementAt(i);
          final userDoc = userDocs[i];

          if (userDoc.exists) {
            final userData = userDoc.data() as Map<String, dynamic>;
            _userDataCache[userId] = {
              'userName': userData['fullName'] ?? userData['name'] ?? 'Unknown User',
              'userEmail': userData['email'] ?? 'No email',
            };
          } else {
            _userDataCache[userId] = {
              'userName': 'User Not Found',
              'userEmail': 'No email',
            };
          }
        }
      } catch (e) {
        print('Error batch fetching user data: $e');
      }
    }

    // Second pass: combine subscription and user data
    for (QueryDocumentSnapshot subscriptionDoc in subscriptionDocs) {
      try {
        final subscriptionData = subscriptionDoc.data() as Map<String, dynamic>;
        final userId = subscriptionData['userId'] ?? subscriptionData['user_id'] ?? '';

        Map<String, dynamic> userData = {
            'userName': 'Unknown User',
            'userEmail': 'No email',
          };

        if (userId.isNotEmpty && _userDataCache.containsKey(userId)) {
          userData = _userDataCache[userId]!;
        }

        // Combine subscription and user data
        Map<String, dynamic> combinedData = {
          ...subscriptionData,
          'userName': userData['userName'],
          'userEmail': userData['userEmail'],
        };
        
        subscriptionsWithUserData.add(combinedData);
      } catch (e) {
        print('Error combining subscription and user data: $e');
        // Add subscription with fallback values if error occurs
        final subscriptionData = subscriptionDoc.data() as Map<String, dynamic>;
        Map<String, dynamic> combinedData = {
          ...subscriptionData,
          'userName': 'Error Loading User',
          'userEmail': 'No email',
        };
        subscriptionsWithUserData.add(combinedData);
      }
    }

    // Cache the processed data
    _allSubscriptions = subscriptionsWithUserData;
    _isInitialDataLoaded = true;

    return subscriptionsWithUserData;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Color(0xFFF16726),
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: Colors.white, size: 28.w),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'User Subscriptions',
          style: TextStyle(
            fontSize: 20.sp,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.refresh, color: Colors.white, size: 24.w),
            onPressed: () {
              setState(() {
                _allSubscriptions.clear();
                _displayedSubscriptions.clear();
                _isLoadingMore = false;
                _hasMoreData = true;
                _isInitialDataLoaded = false;
                _userDataCache.clear();
              });
               // The StreamBuilder will automatically reload the data
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Search and Filter Section
          Container(
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              color: Color(0xFFF16726),
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(24.r),
                bottomRight: Radius.circular(24.r),
              ),
            ),
            child: Column(
              children: [
                // Search Bar
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16.r),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
                        blurRadius: 8,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: TextField(
                    controller: _searchController,
                    onChanged: _onSearchChanged,
                    decoration: InputDecoration(
                      hintText: 'Search by user name or email...',
                      prefixIcon: Icon(Icons.search, color: Color(0xFFF16726)),
                       suffixIcon: _searchQuery.isNotEmpty
                           ? IconButton(
                               icon: Icon(Icons.clear, color: Color(0xFFF16726)),
                               onPressed: () {
                                 _searchController.clear();
                                 _onSearchChanged('');
                               },
                             )
                           : null,
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
                    ),
                  ),
                ),
                SizedBox(height: 16.h),
                // Filter Chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _filterOptions.map((filter) {
                      bool isSelected = _selectedFilter == filter;
                      return Padding(
                        padding: EdgeInsets.only(right: 12.w),
                        child: GestureDetector(
                                                  onTap: () => _onFilterChanged(filter),
                          child: Container(
                            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                            decoration: BoxDecoration(
                              color: isSelected ? Colors.white : Colors.white.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(20.r),
                            ),
                            child: Text(
                              filter,
                              style: TextStyle(
                                color: isSelected ? Color(0xFFF16726) : Colors.white,
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                fontSize: 14.sp,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                   ),
                 ),
                 // Filter Status Info
                 if (_selectedFilter != 'All' || _searchQuery.isNotEmpty) ...[
                   SizedBox(height: 8.h),
                   Container(
                     padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
                     decoration: BoxDecoration(
                       color: Colors.white.withOpacity(0.2),
                       borderRadius: BorderRadius.circular(12.r),
                     ),
                     child: Text(
                       'Showing ${_getFilteredData().length} of ${_allSubscriptions.length} subscriptions',
                       style: TextStyle(
                         color: Colors.white,
                         fontSize: 12.sp,
                         fontWeight: FontWeight.w500,
                       ),
                     ),
                   ),
                 ],
              ],
            ),
          ),
          // Subscription List
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('subscriptions')
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting && !_isInitialDataLoaded) {
                  return Center(
                    child: CircularProgressIndicator(
                      color: Color(0xFFF16726),
                    ),
                  );
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.error_outline,
                          size: 64.w,
                          color: Colors.grey,
                        ),
                        SizedBox(height: 16.h),
                        Text(
                          'Error loading subscriptions',
                          style: TextStyle(
                            fontSize: 16.sp,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  );
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.subscriptions_outlined,
                          size: 64.w,
                          color: Colors.grey,
                        ),
                        SizedBox(height: 16.h),
                        Text(
                          'No subscriptions found',
                          style: TextStyle(
                            fontSize: 18.sp,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey,
                          ),
                        ),
                        SizedBox(height: 8.h),
                        Text(
                          'Active subscriptions will appear here',
                          style: TextStyle(
                            fontSize: 14.sp,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return FutureBuilder<List<Map<String, dynamic>>>(
                  future: _getSubscriptionsWithUserData(snapshot.data!.docs),
                  builder: (context, userDataSnapshot) {
                    if (userDataSnapshot.connectionState == ConnectionState.waiting && !_isInitialDataLoaded) {
                      return Center(
                        child: CircularProgressIndicator(
                          color: Color(0xFFF16726),
                        ),
                      );
                    }

                    if (userDataSnapshot.hasError) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.error_outline,
                              size: 64.w,
                              color: Colors.grey,
                            ),
                            SizedBox(height: 16.h),
                            Text(
                              'Error loading user data',
                              style: TextStyle(
                                fontSize: 16.sp,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      );
                    }

                    // Initialize or update data
                    if (userDataSnapshot.data != null) {
                      _allSubscriptions = userDataSnapshot.data!;
                      // Apply current filters after data is loaded
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) {
                          _applyFilters();
                        }
                      });
                    }

                    return Column(
                      children: [
                        Expanded(
                          child: ListView.builder(
                            controller: _scrollController,
                            padding: EdgeInsets.all(16.w),
                            itemCount: _displayedSubscriptions.length + (_hasMoreData ? 1 : 0),
                            itemBuilder: (context, index) {
                              if (index == _displayedSubscriptions.length) {
                                // Loading indicator at the bottom
                                return Container(
                                  padding: EdgeInsets.all(16.w),
                                  child: Center(
                                    child: CircularProgressIndicator(
                                      color: Color(0xFFF16726),
                                    ),
                                  ),
                                );
                              }

                              final subscription = _displayedSubscriptions[index];
                              
                              final userName = subscription['userName'] ?? 'Unknown User';
                              final userEmail = subscription['userEmail'] ?? 'No email';
                              final subscriptionStatus = subscription['status'] ?? 'Unknown';
                              final subscriptionId = subscription['subscriptionId'] ?? subscription['id'] ?? '';
                              final packageName = subscription['packageName'] ?? subscription['package'] ?? 'Unknown Package';
                              final subscriptionDate = subscription['createdAt'] ?? subscription['subscriptionDate'];
                              final lastPayment = subscription['lastPaymentDate'] ?? subscription['lastPayment'];

                              return _buildSubscriptionCard(
                                userName: userName,
                                userEmail: userEmail,
                                subscriptionStatus: subscriptionStatus,
                                subscriptionId: subscriptionId,
                                packageName: packageName,
                                subscriptionDate: subscriptionDate,
                                lastPayment: lastPayment,
                              );
                            },
                          ),
                        ),
                        // Show loading indicator at bottom when loading more
                        if (_isLoadingMore)
                          Container(
                            padding: EdgeInsets.all(16.w),
                            child: Center(
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  CircularProgressIndicator(
                                    color: Color(0xFFF16726),
                                    strokeWidth: 2,
                                  ),
                                  SizedBox(width: 12.w),
                                  Text(
                                    'Loading more subscriptions...',
                                    style: TextStyle(
                                      color: Color(0xFFF16726),
                                      fontSize: 14.sp,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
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

  Widget _buildSubscriptionCard({
    required String userName,
    required String userEmail,
    required String subscriptionStatus,
    required String subscriptionId,
    required String packageName,
    dynamic subscriptionDate,
    dynamic lastPayment,
  }) {
    Color statusColor;
    IconData statusIcon;
    
    switch (subscriptionStatus.toLowerCase()) {
      case 'active':
        statusColor = Colors.green;
        statusIcon = Icons.check_circle;
        break;
      case 'paused':
        statusColor = Colors.orange;
        statusIcon = Icons.pause_circle;
        break;
      case 'cancelled':
        statusColor = Colors.red;
        statusIcon = Icons.cancel;
        break;
      default:
        statusColor = Colors.grey;
        statusIcon = Icons.help;
    }

    return Container(
      margin: EdgeInsets.only(bottom: 16.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Row
            Row(
              children: [
                CircleAvatar(
                  radius: 24.r,
                  backgroundColor: Color(0xFF28A9BF),
                  child: Text(
                    userName.isNotEmpty ? userName[0].toUpperCase() : 'U',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 18.sp,
                    ),
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        userName,
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.bold,
                          color: Colors.black,
                        ),
                      ),
                      Text(
                        userEmail,
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12.r),
                    border: Border.all(color: statusColor.withOpacity(0.3)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        statusIcon,
                        size: 16.w,
                        color: statusColor,
                      ),
                      SizedBox(width: 4.w),
                      Text(
                        subscriptionStatus.toUpperCase(),
                        style: TextStyle(
                          fontSize: 10.sp,
                          fontWeight: FontWeight.bold,
                          color: statusColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: 16.h),
            // Subscription Details
            Container(
              padding: EdgeInsets.all(12.w),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(12.r),
              ),
              child: Column(
                children: [
                                     _buildDetailRow('Package', packageName, Icons.inventory),
                  SizedBox(height: 8.h),
                  _buildDetailRow('Subscription ID', subscriptionId.isNotEmpty ? subscriptionId : 'N/A', Icons.receipt),
                  if (subscriptionDate != null) ...[
                    SizedBox(height: 8.h),
                    _buildDetailRow('Start Date', _formatDate(subscriptionDate), Icons.calendar_today),
                  ],
                  if (lastPayment != null) ...[
                    SizedBox(height: 8.h),
                    _buildDetailRow('Last Payment', _formatDate(lastPayment), Icons.payment),
                  ],
                ],
              ),
            ),
            SizedBox(height: 16.h),
            // Action Buttons
            Row(
              children: [
                Expanded(
                  child: _buildActionButton(
                    'View Details',
                    Icons.visibility,
                    Color(0xFF28A9BF),
                    () {
                      _showSubscriptionDetails(
                        userName,
                        userEmail,
                        subscriptionStatus,
                        packageName,
                        subscriptionId,
                      );
                    },
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: _buildActionButton(
                    _isManagingSubscription ? 'Managing...' : 'Manage',
                    _isManagingSubscription ? Icons.hourglass_empty : Icons.settings,
                    _isManagingSubscription ? Colors.grey : Color(0xFFF16726),
                    _isManagingSubscription ? null : () {
                      _showManageOptions(userName, subscriptionId, subscriptionStatus);
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, IconData icon) {
    return Row(
      children: [
        Icon(
          icon,
          size: 16.w,
          color: Color(0xFFF16726),
        ),
        SizedBox(width: 8.w),
        Expanded(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.sp,
                  color: Colors.grey.shade600,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                value,
                style: TextStyle(
                  fontSize: 12.sp,
                  color: Colors.black,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildActionButton(String text, IconData icon, Color color, VoidCallback? onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 10.h),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(12.r),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16.w,
              color: Colors.white,
            ),
            SizedBox(width: 6.w),
            Text(
              text,
              style: TextStyle(
                fontSize: 12.sp,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(dynamic date) {
    if (date is Timestamp) {
      return '${date.toDate().day}/${date.toDate().month}/${date.toDate().year}';
    }
    return date.toString();
  }

  void _showSubscriptionDetails(
    String userName,
    String userEmail,
    String status,
    String package,
    String subscriptionId,
  ) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Subscription Details'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('User: $userName'),
            Text('Email: $userEmail'),
            Text('Status: $status'),
            Text('Package: $package'),
            Text('Subscription ID: ${subscriptionId.isNotEmpty ? subscriptionId : 'N/A'}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showManageOptions(String userName, String subscriptionId, String currentStatus) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(20.r),
            topRight: Radius.circular(20.r),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Handle bar
            Container(
              width: 40.w,
              height: 4.h,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2.r),
              ),
            ),
            SizedBox(height: 16.h),
            
            // Title
            Text(
              'Manage Subscription',
              style: TextStyle(
                fontSize: 18.sp,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              'User: $userName',
              style: TextStyle(
                fontSize: 14.sp,
                color: Colors.grey.shade600,
              ),
            ),
            SizedBox(height: 16.h),
            
            // Current status indicator
            Container(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
              decoration: BoxDecoration(
                color: _getStatusColor(currentStatus).withOpacity(0.1),
                borderRadius: BorderRadius.circular(12.r),
                border: Border.all(color: _getStatusColor(currentStatus).withOpacity(0.3)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _getStatusIcon(currentStatus),
                    size: 16.w,
                    color: _getStatusColor(currentStatus),
                  ),
                  SizedBox(width: 6.w),
                  Text(
                    'Status: ${currentStatus.toUpperCase()}',
                    style: TextStyle(
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w600,
                      color: _getStatusColor(currentStatus),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: 20.h),
            
            // Action buttons
            if (currentStatus.toLowerCase() == 'active') ...[
              _buildManageOptionTile(
                'Pause Subscription',
                Icons.pause_circle_outline,
                Colors.orange,
                'Temporarily pause the subscription',
                _isManagingSubscription ? null : () {
                Navigator.pop(context);
                _pauseSubscription(userName, subscriptionId);
              },
                isLoading: _isManagingSubscription,
              ),
            ],
            
            if (currentStatus.toLowerCase() == 'paused') ...[
              _buildManageOptionTile(
                'Resume Subscription',
                Icons.play_circle_outline,
                Colors.green,
                'Reactivate the paused subscription',
                _isManagingSubscription ? null : () {
                Navigator.pop(context);
                _resumeSubscription(userName, subscriptionId);
              },
                isLoading: _isManagingSubscription,
              ),
            ],
            
            // Cancel option is always available
            _buildManageOptionTile(
              'Cancel Subscription',
              Icons.cancel_outlined,
              Colors.red,
              'Permanently cancel the subscription',
              _isManagingSubscription ? null : () {
                Navigator.pop(context);
                _showCancelConfirmation(userName, subscriptionId);
              },
              isLoading: _isManagingSubscription,
            ),
            
            SizedBox(height: 16.h),
            
            // Close button
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  'Close',
                  style: TextStyle(
                    fontSize: 16.sp,
                    color: Colors.grey.shade600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildManageOptionTile(String title, IconData icon, Color color, String subtitle, VoidCallback? onTap, {bool isLoading = false}) {
    return Container(
      margin: EdgeInsets.only(bottom: 12.h),
      child: ListTile(
        contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
        leading: Container(
          padding: EdgeInsets.all(8.w),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8.r),
          ),
          child: isLoading 
              ? SizedBox(
                  width: 24.w,
                  height: 24.w,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(color),
                  ),
                )
              : Icon(icon, color: color, size: 24.w),
        ),
        title: Text(
          title,
          style: TextStyle(
            fontSize: 16.sp,
            fontWeight: FontWeight.w600,
            color: isLoading ? Colors.grey.shade500 : Colors.black87,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: TextStyle(
            fontSize: 12.sp,
            color: isLoading ? Colors.grey.shade400 : Colors.grey.shade600,
          ),
        ),
        onTap: isLoading ? null : onTap,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12.r),
        ),
        tileColor: isLoading ? Colors.grey.shade100 : Colors.grey.shade50,
        enabled: !isLoading,
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'active':
        return Colors.green;
      case 'paused':
        return Colors.orange;
      case 'canceled':
      case 'cancelled':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  IconData _getStatusIcon(String status) {
    switch (status.toLowerCase()) {
      case 'active':
        return Icons.check_circle;
      case 'paused':
        return Icons.pause_circle;
      case 'canceled':
      case 'cancelled':
        return Icons.cancel;
      default:
        return Icons.help;
    }
  }

  /// Shows a confirmation dialog before canceling subscription
  void _showCancelConfirmation(String userName, String subscriptionId) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16.r),
        ),
        title: Row(
          children: [
            Icon(
              Icons.warning_amber_rounded,
              color: Colors.orange,
              size: 28.w,
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Text(
                'Cancel Subscription?',
                style: TextStyle(
                  fontSize: 18.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Are you sure you want to cancel the subscription for $userName?',
              style: TextStyle(
                fontSize: 14.sp,
                color: Colors.black87,
              ),
            ),
            SizedBox(height: 12.h),
            Container(
              padding: EdgeInsets.all(12.w),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8.r),
                border: Border.all(color: Colors.red.withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline,
                    color: Colors.red,
                    size: 20.w,
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Text(
                      'This action cannot be undone. The subscription will be permanently cancelled.',
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: Colors.red.shade700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'No, Keep It',
              style: TextStyle(
                fontSize: 14.sp,
                color: Colors.grey.shade600,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _cancelSubscription(userName, subscriptionId);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8.r),
              ),
            ),
            child: Text(
              'Yes, Cancel It',
              style: TextStyle(
                fontSize: 14.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pauseSubscription(String userName, String subscriptionId) async {
    if (_isManagingSubscription) return; // Prevent multiple operations
    
    setState(() {
      _isManagingSubscription = true;
    });
    
    try {
      // Show loading message
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Pausing subscription for $userName...'),
        backgroundColor: Colors.orange,
      ),
    );

      // Get the subscription document to find the Stripe subscription ID
      final subscriptionDoc = await FirebaseFirestore.instance
          .collection('subscriptions')
          .doc(subscriptionId)
          .get();

      if (!subscriptionDoc.exists) {
        _showErrorSnackBar('Subscription document not found');
        return;
      }

      final subscriptionData = subscriptionDoc.data();
      final stripeSubscriptionId = subscriptionData?['stripeSubscriptionId'] as String?;
      final userId = subscriptionData?['userId'] as String?;
      
      if (stripeSubscriptionId == null || stripeSubscriptionId.isEmpty) {
        _showErrorSnackBar('No Stripe subscription found - this appears to be a local subscription');
        return;
      }

      if (userId == null || userId.isEmpty) {
        _showErrorSnackBar('User ID not found in subscription');
        return;
      }

      // Pause subscription in Stripe
      final stripeResult = await PaymentService.pauseSubscription(
        subscriptionId: stripeSubscriptionId,
      );

      if (stripeResult['success']) {
        // Update subscription document in Firestore
        await subscriptionDoc.reference.update({
          'status': 'paused',
          'isActive': false,
          'pausedAt': FieldValue.serverTimestamp(),
          'resumedAt': null,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        // Update user document
        await FirebaseFirestore.instance.collection('users').doc(userId).update({
          'subscriptionStatus': 'paused',
          'updatedAt': FieldValue.serverTimestamp(),
        });

        // Update transactions collection
        final transactionsQuery = await FirebaseFirestore.instance
            .collection('transactions')
            .where('userId', isEqualTo: userId)
            .where('subscriptionId', isEqualTo: subscriptionId)
            .get();

        for (var doc in transactionsQuery.docs) {
          await doc.reference.update({
            'subscriptionStatus': 'paused',
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }

        // Update bookings collection
        final bookingsQuery = await FirebaseFirestore.instance
            .collection('bookings')
            .where('userId', isEqualTo: userId)
            .where('subscriptionId', isEqualTo: subscriptionId)
            .get();

        for (var doc in bookingsQuery.docs) {
          await doc.reference.update({
            'subscriptionStatus': 'paused',
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }

        // Show success message
        _showSuccessSnackBar('Subscription paused successfully for $userName');
        
        // Refresh the subscription list to show updated status
        _refreshSubscriptions();
        
        print('=== ADMIN SUBSCRIPTION PAUSE SUMMARY ===');
        print('User: $userName');
        print('Firestore Subscription ID: $subscriptionId');
        print('Stripe Subscription ID: $stripeSubscriptionId');
        print('Status: paused');
        print('Collections updated: users, transactions, bookings, subscriptions');
        print('=====================================');
      } else {
        _showErrorSnackBar('Failed to pause subscription: ${stripeResult['error']}');
      }
    } catch (e) {
      print('Error pausing subscription: $e');
      _showErrorSnackBar('Error pausing subscription: $e');
    } finally {
      setState(() {
        _isManagingSubscription = false;
      });
    }
  }

  Future<void> _resumeSubscription(String userName, String subscriptionId) async {
    if (_isManagingSubscription) return; // Prevent multiple operations
    
    setState(() {
      _isManagingSubscription = true;
    });
    
    try {
      // Show loading message
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Resuming subscription for $userName...'),
        backgroundColor: Colors.green,
      ),
    );

      // Get the subscription document to find the Stripe subscription ID
      final subscriptionDoc = await FirebaseFirestore.instance
          .collection('subscriptions')
          .doc(subscriptionId)
          .get();

      if (!subscriptionDoc.exists) {
        _showErrorSnackBar('Subscription document not found');
        return;
      }

      final subscriptionData = subscriptionDoc.data();
      final stripeSubscriptionId = subscriptionData?['stripeSubscriptionId'] as String?;
      final userId = subscriptionData?['userId'] as String?;
      
      if (stripeSubscriptionId == null || stripeSubscriptionId.isEmpty) {
        _showErrorSnackBar('No Stripe subscription found - this appears to be a local subscription');
        return;
      }

      if (userId == null || userId.isEmpty) {
        _showErrorSnackBar('User ID not found in subscription');
        return;
      }

      // Resume subscription in Stripe
      final stripeResult = await PaymentService.resumeSubscription(
        subscriptionId: stripeSubscriptionId,
      );

      if (stripeResult['success']) {
        // Update subscription document in Firestore
        await subscriptionDoc.reference.update({
          'status': 'active',
          'isActive': true,
          'resumedAt': FieldValue.serverTimestamp(),
          'pausedAt': null,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        // Update user document
        await FirebaseFirestore.instance.collection('users').doc(userId).update({
          'subscriptionStatus': 'active',
          'updatedAt': FieldValue.serverTimestamp(),
        });

        // Update transactions collection
        final transactionsQuery = await FirebaseFirestore.instance
            .collection('transactions')
            .where('userId', isEqualTo: userId)
            .where('subscriptionId', isEqualTo: subscriptionId)
            .get();

        for (var doc in transactionsQuery.docs) {
          await doc.reference.update({
            'subscriptionStatus': 'active',
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }

        // Update bookings collection
        final bookingsQuery = await FirebaseFirestore.instance
            .collection('bookings')
            .where('userId', isEqualTo: userId)
            .where('subscriptionId', isEqualTo: subscriptionId)
            .get();

        for (var doc in bookingsQuery.docs) {
          await doc.reference.update({
            'subscriptionStatus': 'active',
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }

        // Show success message
        _showSuccessSnackBar('Subscription resumed successfully for $userName');
        
        // Refresh the subscription list to show updated status
        _refreshSubscriptions();
        
        print('=== ADMIN SUBSCRIPTION RESUME SUMMARY ===');
        print('User: $userName');
        print('Firestore Subscription ID: $subscriptionId');
        print('Stripe Subscription ID: $stripeSubscriptionId');
        print('Status: active');
        print('Collections updated: users, transactions, bookings, subscriptions');
        print('=====================================');
      } else {
        _showErrorSnackBar('Failed to resume subscription: ${stripeResult['error']}');
      }
    } catch (e) {
      print('Error resuming subscription: $e');
      _showErrorSnackBar('Error resuming subscription: $e');
    } finally {
      setState(() {
        _isManagingSubscription = false;
      });
    }
  }

  Future<void> _cancelSubscription(String userName, String subscriptionId) async {
    if (_isManagingSubscription) return; // Prevent multiple operations
    
    setState(() {
      _isManagingSubscription = true;
    });
    
    try {
      // Show loading message
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Cancelling subscription for $userName...'),
        backgroundColor: Colors.red,
      ),
    );

      // Get the subscription document to find the Stripe subscription ID
      final subscriptionDoc = await FirebaseFirestore.instance
          .collection('subscriptions')
          .doc(subscriptionId)
          .get();

      if (!subscriptionDoc.exists) {
        _showErrorSnackBar('Subscription document not found');
        return;
      }

      final subscriptionData = subscriptionDoc.data();
      final stripeSubscriptionId = subscriptionData?['stripeSubscriptionId'] as String?;
      final userId = subscriptionData?['userId'] as String?;
      
      if (stripeSubscriptionId == null || stripeSubscriptionId.isEmpty) {
        _showErrorSnackBar('No Stripe subscription found - this appears to be a local subscription');
        return;
      }

      if (userId == null || userId.isEmpty) {
        _showErrorSnackBar('User ID not found in subscription');
        return;
      }

      // Cancel subscription in Stripe
      final stripeResult = await PaymentService.cancelSubscription(
        subscriptionId: stripeSubscriptionId,
      );

      if (stripeResult['success']) {
        // Update subscription document in Firestore
        await subscriptionDoc.reference.update({
          'status': 'canceled',
          'isActive': false,
          'cancelledAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });

        // Update user document
        await FirebaseFirestore.instance.collection('users').doc(userId).update({
          'subscriptionStatus': 'canceled',
          'hasActiveSubscription': false,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        // Update transactions collection
        final transactionsQuery = await FirebaseFirestore.instance
            .collection('transactions')
            .where('userId', isEqualTo: userId)
            .where('subscriptionId', isEqualTo: subscriptionId)
            .get();

        for (var doc in transactionsQuery.docs) {
          await doc.reference.update({
            'subscriptionStatus': 'canceled',
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }

        // Update bookings collection
        final bookingsQuery = await FirebaseFirestore.instance
            .collection('bookings')
            .where('userId', isEqualTo: userId)
            .where('subscriptionId', isEqualTo: subscriptionId)
            .get();

        for (var doc in bookingsQuery.docs) {
          await doc.reference.update({
            'subscriptionStatus': 'canceled',
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }

        // Show success message
        _showSuccessSnackBar('Subscription cancelled successfully for $userName');
        
        // Refresh the subscription list to show updated status
        _refreshSubscriptions();
        
        print('=== ADMIN SUBSCRIPTION CANCEL SUMMARY ===');
        print('User: $userName');
        print('Firestore Subscription ID: $subscriptionId');
        print('Stripe Subscription ID: $stripeSubscriptionId');
        print('Status: canceled');
        print('Collections updated: users, transactions, bookings, subscriptions');
        print('=====================================');
      } else {
        _showErrorSnackBar('Failed to cancel subscription: ${stripeResult['error']}');
      }
    } catch (e) {
      print('Error cancelling subscription: $e');
      _showErrorSnackBar('Error cancelling subscription: $e');
    } finally {
      setState(() {
        _isManagingSubscription = false;
      });
    }
  }

  /// Shows a success snackbar message
  void _showSuccessSnackBar(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 3),
        ),
      );
    }
  }

  /// Shows an error snackbar message
  void _showErrorSnackBar(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 5),
        ),
      );
    }
  }

  /// Refreshes the subscription list to show updated statuses
  void _refreshSubscriptions() {
    setState(() {
      _allSubscriptions.clear();
      _displayedSubscriptions.clear();
      _isLoadingMore = false;
      _hasMoreData = true;
    });
    
    // The StreamBuilder will automatically reload the data
    // and then we'll apply the current filters
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _applyFilters();
      }
    });
  }
}
