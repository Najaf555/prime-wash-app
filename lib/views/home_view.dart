import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dashboard_view.dart';
import 'message_view.dart';
import 'notification_view.dart';
import 'user_profile.dart';
import 'payment_method_view.dart';
import 'book_details_pck.dart';
import '../widget/bottom_nav_bar.dart';
import '../services/payment_service.dart';
import 'pdf_viewer_view.dart';

class HomeView extends StatefulWidget {
  final bool isAdmin;
  
  const HomeView({super.key, this.isAdmin = false});

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> with WidgetsBindingObserver {
  int _selectedIndex = 0;
  bool _showBottomNav = true;
  String? _userId;
  String? _userEmail;
  String _subscriptionStatus = 'active';
  bool _hasActiveSubscription = false;
  String? _activePackageName;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _getCurrentUser();
    _fetchSubscriptionStatus();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Refresh subscription status when returning to this screen
    print('🔄 didChangeDependencies called - refreshing subscription status');
    _fetchSubscriptionStatus();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      // Refresh data when app becomes active
      print('🔄 App resumed - refreshing subscription data');
      _fetchSubscriptionStatus();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _getCurrentUser() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      setState(() {
        _userId = user.uid;
        _userEmail = user.email;
      });
    }
  }

  Future<void> _fetchSubscriptionStatus() async {
    if (_userId == null) return;
    
    try {
      print('🔄 Fetching subscription status for user: $_userId');
    final userDoc = await FirebaseFirestore.instance.collection('users').doc(_userId).get();
      
    if (userDoc.exists) {
      final userData = userDoc.data() as Map<String, dynamic>?;
        if (userData != null) {
          final newSubscriptionStatus = userData['subscriptionStatus'] ?? 'inactive';
          final newHasActiveSubscription = userData['hasActiveSubscription'] ?? false;
          final newActivePackageName = userData['activePackageName'] as String?;
          
          print('📊 User data retrieved:');
          print('  - subscriptionStatus: $newSubscriptionStatus');
          print('  - hasActiveSubscription: $newHasActiveSubscription');
          print('  - activePackageName: $newActivePackageName');
          
          // Check if this is a one-time service
          if (newActivePackageName != null && 
              (newActivePackageName.contains('Interior Deep Cleaning') || 
               newActivePackageName.contains('In & Out Wash') || 
               newActivePackageName.contains('Exterior Polishing'))) {
            print('🎯 One-time service detected: $newActivePackageName');
          }
          
        setState(() {
            _subscriptionStatus = newSubscriptionStatus;
            _hasActiveSubscription = newHasActiveSubscription;
            _activePackageName = newActivePackageName;
          });
          
          print('✅ Subscription status updated:');
          print('  - Status: $_subscriptionStatus');
          print('  - Has Active Subscription: $_hasActiveSubscription');
          print('  - Active Package Name: $_activePackageName');
          print('  - My Service section visible: $_hasActiveSubscription');
          
          // Check if this is a one-time service
          if (_activePackageName != null && _activePackageName!.contains('Interior Deep Cleaning') || 
              _activePackageName!.contains('In & Out Wash') || 
              _activePackageName!.contains('Exterior Polishing')) {
            print('🎯 One-time service detected in My Service section: $_activePackageName');
          }
        } else {
          print('❌ User data is null');
        }
      } else {
        print('❌ User document does not exist');
      }
    } catch (e) {
      print('❌ Error fetching subscription status: $e');
    }
  }

  /// Force refresh all data - useful when returning from other screens
  Future<void> _refreshData() async {
    print('🔄 Force refreshing all data...');
    await _getCurrentUser();
    await _fetchSubscriptionStatus();
    print('✅ Data refresh completed');
  }

  /// Refresh subscription data when returning to home screen
  void _onReturnToHome() {
    print('🔄 User returned to home screen - refreshing subscription data');
    _fetchSubscriptionStatus();
  }





  Future<void> _togglePauseResumeSubscription() async {
    try {
      final userDoc = await FirebaseFirestore.instance.collection('users').doc(_userId).get();
      if (!userDoc.exists) {
        _showErrorSnackBar('User not found');
        return;
      }
      final userData = userDoc.data();
      final firestoreSubscriptionId = userData?['subscriptionId'] as String?;
      if (firestoreSubscriptionId == null || firestoreSubscriptionId.isEmpty) {
        _showErrorSnackBar('No active subscription found');
        return;
      }

      // Get the Stripe subscription ID from the subscription document
      final subscriptionDoc = await FirebaseFirestore.instance
          .collection('subscriptions')
          .doc(firestoreSubscriptionId)
          .get();

      if (!subscriptionDoc.exists) {
        _showErrorSnackBar('Subscription document not found');
        print('Error: Subscription document $firestoreSubscriptionId not found for user $_userId');
        return;
      }

      final subscriptionData = subscriptionDoc.data();
      final stripeSubscriptionId = subscriptionData?['stripeSubscriptionId'] as String?;
      
      if (stripeSubscriptionId == null || stripeSubscriptionId.isEmpty) {
        _showErrorSnackBar('No Stripe subscription found - this appears to be a local subscription');
        print('Error: Subscription $firestoreSubscriptionId has no Stripe subscription ID');
        return;
      }

      print('Found Stripe subscription ID: $stripeSubscriptionId for Firestore subscription: $firestoreSubscriptionId');

      if (_subscriptionStatus == 'active') {
        // Pause
        final stripeResult = await PaymentService.pauseSubscription(subscriptionId: stripeSubscriptionId);
        if (stripeResult['success']) {
          await FirebaseFirestore.instance.collection('users').doc(_userId).update({
            'subscriptionStatus': 'paused',
            'updatedAt': FieldValue.serverTimestamp(),
          });
          final bookingsQuery = await FirebaseFirestore.instance
              .collection('bookings')
              .where('userId', isEqualTo: _userId)
              .where('subscriptionId', isEqualTo: firestoreSubscriptionId)
              .get();
          for (var doc in bookingsQuery.docs) {
            await doc.reference.update({
              'subscriptionStatus': 'paused',
              'updatedAt': FieldValue.serverTimestamp(),
            });
          }

          // Update subscription document in subscriptions collection
          try {
            final subscriptionQuery = await FirebaseFirestore.instance
                .collection('subscriptions')
                .where('userId', isEqualTo: _userId)
                .where('subscriptionId', isEqualTo: firestoreSubscriptionId)
                .limit(1)
                .get();

            if (subscriptionQuery.docs.isNotEmpty) {
              await subscriptionQuery.docs.first.reference.update({
                'status': 'paused',
                'isActive': false,
                'pausedAt': FieldValue.serverTimestamp(),
                'resumedAt': null,
                'updatedAt': FieldValue.serverTimestamp(),
              });
              print('Subscription document updated to paused status');
            } else {
              print('Warning: No subscription document found to update');
            }
          } catch (e) {
            print('Error updating subscription document: $e');
            // Don't fail the entire operation if subscription update fails
          }

          setState(() {
            _subscriptionStatus = 'paused';
          });
          _showSuccessSnackBar('Subscription paused successfully');
          
          print('=== SUBSCRIPTION PAUSE SUMMARY (Toggle) ===');
          print('User ID: $_userId');
          print('Firestore Subscription ID: $firestoreSubscriptionId');
          print('Stripe Subscription ID: $stripeSubscriptionId');
          print('Status: paused');
          print('Collections updated: users, bookings, subscriptions');
          print('=====================================');
        } else {
          _showErrorSnackBar('Failed to pause subscription: ${stripeResult['error']}');
        }
      } else if (_subscriptionStatus == 'paused') {
        // Resume
        final stripeResult = await PaymentService.resumeSubscription(subscriptionId: stripeSubscriptionId);
        if (stripeResult['success']) {
          await FirebaseFirestore.instance.collection('users').doc(_userId).update({
            'subscriptionStatus': 'active',
            'updatedAt': FieldValue.serverTimestamp(),
          });
          final bookingsQuery = await FirebaseFirestore.instance
              .collection('bookings')
              .where('userId', isEqualTo: _userId)
              .where('subscriptionId', isEqualTo: firestoreSubscriptionId)
              .get();
          for (var doc in bookingsQuery.docs) {
            await doc.reference.update({
              'subscriptionStatus': 'active',
              'updatedAt': FieldValue.serverTimestamp(),
            });
          }

          // Update subscription document in subscriptions collection
          try {
            final subscriptionQuery = await FirebaseFirestore.instance
                .collection('subscriptions')
                .where('userId', isEqualTo: _userId)
                .where('subscriptionId', isEqualTo: firestoreSubscriptionId)
                .limit(1)
                .get();

            if (subscriptionQuery.docs.isNotEmpty) {
              await subscriptionQuery.docs.first.reference.update({
                'status': 'active',
                'isActive': true,
                'resumedAt': FieldValue.serverTimestamp(),
                'pausedAt': null,
                'updatedAt': FieldValue.serverTimestamp(),
              });
              print('Subscription document updated to active status');
            } else {
              print('Warning: No subscription document found to update');
            }
          } catch (e) {
            print('Error updating subscription document: $e');
            // Don't fail the entire operation if subscription update fails
          }

          setState(() {
            _subscriptionStatus = 'active';
          });
          _showSuccessSnackBar('Subscription resumed successfully');
          
          print('=== SUBSCRIPTION RESUME SUMMARY (Toggle) ===');
          print('User ID: $_userId');
          print('Firestore Subscription ID: $firestoreSubscriptionId');
          print('Stripe Subscription ID: $stripeSubscriptionId');
          print('Status: active');
          print('Collections updated: users, bookings, subscriptions');
          print('=====================================');
        } else {
          _showErrorSnackBar('Failed to resume subscription: ${stripeResult['error']}');
        }
      }
    } catch (e) {
      _showErrorSnackBar('Error updating subscription: $e');
    }
  }

  void _showOngoingServiceSheet() async {
    setState(() => _showBottomNav = false);
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => OngoingServiceSheet(
        onCancelSubscription: _cancelSubscription,
        onPauseResumeSubscription: _togglePauseResumeSubscription,
        onViewInvoice: _handleViewInvoice,
        subscriptionStatus: _subscriptionStatus,
        userId: _userId,
      ),
    );
    setState(() => _showBottomNav = true);
  }

  /// Handles navigation to the invoice viewer
  void _handleViewInvoice(String? subscriptionId) {
    print('_handleViewInvoice called with subscriptionId: $subscriptionId');
    
    // Add a small delay to ensure the bottom sheet is fully closed
    Future.delayed(Duration(milliseconds: 300), () {
      if (mounted) {
        try {
          print('Navigating to PDFViewerView...');
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => PDFViewerView(
                title: 'Subscription Invoice',
                documentType: 'invoice',
                documentId: subscriptionId,
              ),
            ),
          );
          print('Navigation successful');
        } catch (e) {
          print('Error navigating to PDF viewer: $e');
          _showErrorSnackBar('Error opening invoice viewer: $e');
        }
      } else {
        print('Widget not mounted, cannot navigate');
      }
    });
  }

  void _showInOutWashSheet() async {
    setState(() => _showBottomNav = false);
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => InOutWashSheet(userId: _userId ?? ''),
    );
    setState(() => _showBottomNav = true);
  }

  void _showInteriorDeepCleaningSheet() async {
    setState(() => _showBottomNav = false);
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => InteriorDeepCleaningSheet(userId: _userId ?? ''),
    );
    setState(() => _showBottomNav = true);
  }

  void _showExteriorPolishingSheet() async {
    setState(() => _showBottomNav = false);
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => ExteriorPolishingSheet(userId: _userId ?? ''),
    );
    setState(() => _showBottomNav = true);
  }

  /// Creates a PENDING subscription document when user taps "Get Clean"
  /// This subscription will remain PENDING until payment is confirmed
  /// The "My Services" section will NOT appear until payment confirmation
  Future<void> _createPackageSubscription(String packageId, String packageName) async {
    if (_userId == null) return;
    
    try {
      print('🔄 Creating PENDING package subscription for user $_userId, package: $packageName');
      
      // Create a subscription document with PENDING status (not active yet)
      final subscriptionRef = FirebaseFirestore.instance.collection('subscriptions').doc();
      final subscriptionId = subscriptionRef.id;
      
      await subscriptionRef.set({
        'subscriptionId': subscriptionId,
        'userId': _userId,
        'packageId': packageId,
        'packageName': packageName,
        'status': 'pending', // PENDING until payment is confirmed
        'isActive': false, // Not active until payment is confirmed
        'type': 'package',
        'frequency': 'weekly',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      
      print('✅ PENDING subscription document created with ID: $subscriptionId');
      print('ℹ️  Subscription will be activated after payment confirmation');
      print('ℹ️  "My Services" section will NOT appear until payment is confirmed');
      
      // DO NOT update user document yet - wait for payment confirmation
      // DO NOT update local state yet - wait for payment confirmation
      // DO NOT refresh subscription status yet - wait for payment confirmation
      
      print('✅ PENDING package subscription created successfully for: $packageName');
      
    } catch (e) {
      print('❌ Error creating pending package subscription: $e');
      rethrow;
    }
  }

  /// Cancels the user's subscription
  Future<void> _cancelSubscription() async {
    try {
      // Get user's subscription ID from Firestore
      final userDoc = await FirebaseFirestore.instance.collection('users').doc(_userId).get();
      if (!userDoc.exists) {
        _showErrorSnackBar('User not found');
        return;
      }

      final userData = userDoc.data();
      final firestoreSubscriptionId = userData?['subscriptionId'] as String?;
      
      if (firestoreSubscriptionId == null || firestoreSubscriptionId.isEmpty) {
        _showErrorSnackBar('No active subscription found');
        return;
      }

      // Get the Stripe subscription ID from the subscription document
      final subscriptionDoc = await FirebaseFirestore.instance
          .collection('subscriptions')
          .doc(firestoreSubscriptionId)
          .get();

      if (!subscriptionDoc.exists) {
        _showErrorSnackBar('Subscription document not found');
        print('Error: Subscription document $firestoreSubscriptionId not found for user $_userId');
        return;
      }

      final subscriptionData = subscriptionDoc.data();
      final stripeSubscriptionId = subscriptionData?['stripeSubscriptionId'] as String?;
      
      if (stripeSubscriptionId == null || stripeSubscriptionId.isEmpty) {
        _showErrorSnackBar('No Stripe subscription found - this appears to be a local subscription');
        print('Error: Subscription $firestoreSubscriptionId has no Stripe subscription ID');
        return;
      }

      print('Found Stripe subscription ID: $stripeSubscriptionId for Firestore subscription: $firestoreSubscriptionId');

      // Cancel subscription in Stripe
      final stripeResult = await PaymentService.cancelSubscription(
        subscriptionId: stripeSubscriptionId,
      );

      if (stripeResult['success']) {
        // Update Firestore user document
        await FirebaseFirestore.instance.collection('users').doc(_userId).update({
          'subscriptionStatus': 'canceled',
          'hasActiveSubscription': false,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        // Update transactions collection
        final transactionsQuery = await FirebaseFirestore.instance
            .collection('transactions')
            .where('userId', isEqualTo: _userId)
            .where('subscriptionId', isEqualTo: firestoreSubscriptionId)
            .get();

        for (var doc in transactionsQuery.docs) {
          await doc.reference.update({
            'subscriptionStatus': 'canceled',
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }

        // Update bookings collection if needed
        final bookingsQuery = await FirebaseFirestore.instance
            .collection('bookings')
            .where('userId', isEqualTo: _userId)
            .where('subscriptionId', isEqualTo: firestoreSubscriptionId)
            .get();

        for (var doc in bookingsQuery.docs) {
          await doc.reference.update({
            'subscriptionStatus': 'canceled',
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }

        // Update subscription document in subscriptions collection
        try {
          final subscriptionQuery = await FirebaseFirestore.instance
              .collection('subscriptions')
              .where('userId', isEqualTo: _userId)
              .where('subscriptionId', isEqualTo: firestoreSubscriptionId)
              .limit(1)
              .get();

          if (subscriptionQuery.docs.isNotEmpty) {
            await subscriptionQuery.docs.first.reference.update({
              'status': 'canceled',
              'isActive': false,
              'cancelledAt': FieldValue.serverTimestamp(),
              'updatedAt': FieldValue.serverTimestamp(),
            });
            print('Subscription document updated to canceled status');
          } else {
            print('Warning: No subscription document found to update');
          }
        } catch (e) {
          print('Error updating subscription document: $e');
          // Don't fail the entire operation if subscription update fails
        }

        // Update local state
        setState(() {
          _subscriptionStatus = 'canceled';
        });

        _showSuccessSnackBar('Subscription canceled successfully');
        
        print('=== SUBSCRIPTION CANCEL SUMMARY ===');
        print('User ID: $_userId');
        print('Firestore Subscription ID: $firestoreSubscriptionId');
        print('Stripe Subscription ID: $stripeSubscriptionId');
        print('Status: canceled');
        print('Collections updated: users, transactions, bookings, subscriptions');
        print('=====================================');
        
        // Refresh subscription status
        await _fetchSubscriptionStatus();
      } else {
        _showErrorSnackBar('Failed to cancel subscription: ${stripeResult['error']}');
      }
    } catch (e) {
      print('Error canceling subscription: $e');
      _showErrorSnackBar('Error canceling subscription: $e');
    }
  }

  /// Pauses or resumes the user's subscription
  Future<void> _pauseSubscription() async {
    try {
      // Get user's subscription ID from Firestore
      final userDoc = await FirebaseFirestore.instance.collection('users').doc(_userId).get();
      if (!userDoc.exists) {
        _showErrorSnackBar('User not found');
        return;
      }

      final userData = userDoc.data();
      final firestoreSubscriptionId = userData?['subscriptionId'] as String?;
      
      if (firestoreSubscriptionId == null || firestoreSubscriptionId.isEmpty) {
        _showErrorSnackBar('No active subscription found');
        return;
      }

      // Get the Stripe subscription ID from the subscription document
      final subscriptionDoc = await FirebaseFirestore.instance
          .collection('subscriptions')
          .doc(firestoreSubscriptionId)
          .get();

      if (!subscriptionDoc.exists) {
        _showErrorSnackBar('Subscription document not found');
        print('Error: Subscription document $firestoreSubscriptionId not found for user $_userId');
        return;
      }

      final subscriptionData = subscriptionDoc.data();
      final stripeSubscriptionId = subscriptionData?['stripeSubscriptionId'] as String?;
      
      if (stripeSubscriptionId == null || stripeSubscriptionId.isEmpty) {
        _showErrorSnackBar('No Stripe subscription found - this appears to be a local subscription');
        print('Error: Subscription $firestoreSubscriptionId has no Stripe subscription ID');
        return;
      }

      print('Found Stripe subscription ID: $stripeSubscriptionId for Firestore subscription: $firestoreSubscriptionId');

      // Determine action based on current status
      final isCurrentlyPaused = _subscriptionStatus == 'paused';
      
      if (isCurrentlyPaused) {
        // Resume subscription
        final stripeResult = await PaymentService.resumeSubscription(
          subscriptionId: stripeSubscriptionId,
        );

        if (stripeResult['success']) {
          // Update Firestore user document
          await FirebaseFirestore.instance.collection('users').doc(_userId).update({
            'subscriptionStatus': 'active',
            'updatedAt': FieldValue.serverTimestamp(),
          });

          // Update transactions collection
          final transactionsQuery = await FirebaseFirestore.instance
              .collection('transactions')
              .where('userId', isEqualTo: _userId)
              .where('subscriptionId', isEqualTo: firestoreSubscriptionId)
              .get();

          for (var doc in transactionsQuery.docs) {
            await doc.reference.update({
              'subscriptionStatus': 'active',
              'updatedAt': FieldValue.serverTimestamp(),
            });
          }

          // Update bookings collection if needed
          final bookingsQuery = await FirebaseFirestore.instance
              .collection('bookings')
              .where('userId', isEqualTo: _userId)
              .where('subscriptionId', isEqualTo: firestoreSubscriptionId)
              .get();

          for (var doc in bookingsQuery.docs) {
            await doc.reference.update({
              'subscriptionStatus': 'active',
              'updatedAt': FieldValue.serverTimestamp(),
            });
          }

          // Update subscription document in subscriptions collection
          try {
            final subscriptionQuery = await FirebaseFirestore.instance
                .collection('subscriptions')
                .where('userId', isEqualTo: _userId)
                .where('subscriptionId', isEqualTo: firestoreSubscriptionId)
                .limit(1)
                .get();

            if (subscriptionQuery.docs.isNotEmpty) {
              await subscriptionQuery.docs.first.reference.update({
                'status': 'active',
                'isActive': true,
                'resumedAt': FieldValue.serverTimestamp(),
                'pausedAt': null,
                'updatedAt': FieldValue.serverTimestamp(),
              });
              print('Subscription document updated to active status');
            } else {
              print('Warning: No subscription document found to update');
            }
          } catch (e) {
            print('Error updating subscription document: $e');
            // Don't fail the entire operation if subscription update fails
          }

          // Update local state
          setState(() {
            _subscriptionStatus = 'active';
          });

          _showSuccessSnackBar('Subscription resumed successfully');
          
          print('=== SUBSCRIPTION RESUME SUMMARY ===');
          print('User ID: $_userId');
          print('Firestore Subscription ID: $firestoreSubscriptionId');
          print('Stripe Subscription ID: $stripeSubscriptionId');
          print('Status: active');
          print('Collections updated: users, transactions, bookings, subscriptions');
          print('=====================================');
          
          // Refresh subscription status
          await _fetchSubscriptionStatus();
        } else {
          _showErrorSnackBar('Failed to resume subscription: ${stripeResult['error']}');
        }
      } else {
        // Pause subscription
        final stripeResult = await PaymentService.pauseSubscription(
          subscriptionId: stripeSubscriptionId,
        );

        if (stripeResult['success']) {
          // Update Firestore user document
          await FirebaseFirestore.instance.collection('users').doc(_userId).update({
            'subscriptionStatus': 'paused',
            'updatedAt': FieldValue.serverTimestamp(),
          });

          // Update transactions collection
          final transactionsQuery = await FirebaseFirestore.instance
              .collection('transactions')
              .where('userId', isEqualTo: _userId)
              .where('subscriptionId', isEqualTo: firestoreSubscriptionId)
              .get();

          for (var doc in transactionsQuery.docs) {
            await doc.reference.update({
              'subscriptionStatus': 'paused',
              'updatedAt': FieldValue.serverTimestamp(),
            });
          }

          // Update bookings collection if needed
          final bookingsQuery = await FirebaseFirestore.instance
              .collection('bookings')
              .where('userId', isEqualTo: _userId)
              .where('subscriptionId', isEqualTo: firestoreSubscriptionId)
              .get();

          for (var doc in bookingsQuery.docs) {
            await doc.reference.update({
              'subscriptionStatus': 'paused',
              'updatedAt': FieldValue.serverTimestamp(),
            });
          }

          // Update subscription document in subscriptions collection
          try {
            final subscriptionQuery = await FirebaseFirestore.instance
                .collection('subscriptions')
                .where('userId', isEqualTo: _userId)
                .where('subscriptionId', isEqualTo: firestoreSubscriptionId)
                .limit(1)
                .get();

            if (subscriptionQuery.docs.isNotEmpty) {
              await subscriptionQuery.docs.first.reference.update({
                'status': 'paused',
                'isActive': false,
                'pausedAt': FieldValue.serverTimestamp(),
                'resumedAt': null,
                'updatedAt': FieldValue.serverTimestamp(),
              });
              print('Subscription document updated to paused status');
            } else {
              print('Warning: No subscription document found to update');
            }
          } catch (e) {
            print('Error updating subscription document: $e');
            // Don't fail the entire operation if subscription update fails
          }

          // Update local state
          setState(() {
            _subscriptionStatus = 'paused';
          });

          _showSuccessSnackBar('Subscription paused successfully');
          
          print('=== SUBSCRIPTION PAUSE SUMMARY ===');
          print('User ID: $_userId');
          print('Firestore Subscription ID: $firestoreSubscriptionId');
          print('Stripe Subscription ID: $stripeSubscriptionId');
          print('Status: paused');
          print('Collections updated: users, transactions, bookings, subscriptions');
          print('=====================================');
          
          // Refresh subscription status
          await _fetchSubscriptionStatus();
        } else {
          _showErrorSnackBar('Failed to pause subscription: ${stripeResult['error']}');
        }
      }
    } catch (e) {
      print('Error pausing/resuming subscription: $e');
      _showErrorSnackBar('Error pausing/resuming subscription: $e');
    }
  }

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

  void _showErrorSnackBar(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 3),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          SafeArea(
            child: SingleChildScrollView(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.w),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(height: 16.h),
                    // Top bar
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 18.r,
                          backgroundImage: AssetImage('assets/images/user1.png'),
                        ),
                        SizedBox(width: 8.w),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Welcome!', style: TextStyle(fontSize: 13.sp, color: Colors.black54)),
                            Text('John Doe', style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold)),
                          ],
                        ),
                        const Spacer(),
                        IconButton(
                          icon: const Icon(Icons.notifications_none_outlined),
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (context) => NotificationView(isAdmin: widget.isAdmin)),
                            );
                          },
                        ),
                        IconButton(
                          icon: const Icon(Icons.headphones_outlined),
                          onPressed: () {},
                        ),
                      ],
                    ),
                    SizedBox(height: 16.h),
                    // Promo card
                    Container(
                      width: double.infinity,
                      height: 297.h,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE86B2A),
                        borderRadius: BorderRadius.circular(28.r),
                      ),
                      child: Stack(
                        children: [
                          // Car image slightly upper in the card
                          Align(
                            alignment: Alignment(0, -0.5),
                            child: Padding(
                              padding: EdgeInsets.only(top: 8.h),
                            child: Image.asset(
                              'assets/images/car.png',
                                height: 120.h,
                                fit: BoxFit.contain,
                              ),
                            ),
                          ),
                          // Bottom content: text and button
                          Positioned(
                            left: 20.w,
                            right: 20.w,
                            bottom: 24.h,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                          Text(
                            'Bonanza! Bonanza!!',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16.sp,
                            ),
                          ),
                          SizedBox(height: 4.h),
                                      Text(
                                  'Get 50% off after 4 washes with a check',
                                  style: TextStyle(color: Colors.white, fontSize: 13.sp),
                                      ),
                                    ],
                                  ),
                                ),
                                SizedBox(width: 12.w),
                                SizedBox(
                                  width: 125.w,
                                  height: 30.h,
                                  child: ElevatedButton(
                                onPressed: () {},
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF23A6B7),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(20.r),
                                  ),
                                  elevation: 0,
                                      padding: EdgeInsets.zero,
                                    ),
                                    child: Text(
                                      'Schedule a Wash',
                                      style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 12),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Only show My Service section if user has active subscription or one-time service
                    if (_hasActiveSubscription) ...[
                    SizedBox(height: 24.h),
                    Text('My services', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16.sp)),
                    SizedBox(height: 8.h),
                    // My services chip
                    Row(
                      children: [
                        GestureDetector(
                          onTap: _showOngoingServiceSheet,
                          child: Container(
                            width: 340.w,
                            height: 60.h,
                            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 4.h),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF3DB6C6), Color(0xFFE86B2A)],
                                begin: Alignment.centerLeft,
                                end: Alignment.centerRight,
                              ),
                              border: Border.all(color: Color(0xFFE86B2A), width: 3),
                              borderRadius: BorderRadius.circular(30.r),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    Container(
                                      width: 44.w,
                                      height: 44.w,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(color: Color(0xFF3DB6C6), width: 3),
                                      ),
                                      child: ClipOval(
                                        child: Image.asset('assets/images/user1.png', fit: BoxFit.cover),
                                      ),
                                    ),
                                    Positioned(
                                      bottom: -2,
                                      left: -2,
                                      child: Container(
                                        width: 14.w,
                                        height: 14.w,
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          shape: BoxShape.circle,
                                          border: Border.all(color: Colors.white, width: 2),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                SizedBox(width: 12.w),
                                Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          _activePackageName ?? '1x Cleaning / week',
                                    style: TextStyle(color: Colors.white, fontSize: 14.sp, fontWeight: FontWeight.w500),
                                        ),
                                        // Show service type indicator
                                        if (_activePackageName != null && 
                                            (_activePackageName!.contains('Interior Deep Cleaning') || 
                                             _activePackageName!.contains('In & Out Wash') || 
                                             _activePackageName!.contains('Exterior Polishing')))
                                          Text(
                                            'One-time Service',
                                            style: TextStyle(color: Colors.white70, fontSize: 11.sp, fontWeight: FontWeight.w400),
                                          ),
                                      ],
                                  ),
                                ),
                                Container(
                                  padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 6.h),
                                  decoration: BoxDecoration(
                                    color: Color(0xFF23A6B7),
                                    borderRadius: BorderRadius.circular(16.r),
                                  ),
                                  child: Text(
                                      // Show appropriate status based on service type
                                      _activePackageName != null && 
                                      (_activePackageName!.contains('Interior Deep Cleaning') || 
                                       _activePackageName!.contains('In & Out Wash') || 
                                       _activePackageName!.contains('Exterior Polishing'))
                                          ? 'Booked'
                                          : 'Ongoing',
                                    style: TextStyle(color: Colors.white, fontSize: 13.sp, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 24.h),
                    ],
                    Text('One time Services', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16.sp)),
                    SizedBox(height: 8.h),
                    // One time services
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                      children: [
                        GestureDetector(
                          onTap: _showInOutWashSheet,
                          child: _serviceCard('In & Out Wash', Icons.local_car_wash, color: Color(0xFF23A6B7)),
                        ),
                          SizedBox(width: 12.w),
                        GestureDetector(
                          onTap: _showInteriorDeepCleaningSheet,
                          child: _serviceCard('Interior Deep Cleaning', Icons.cleaning_services, color: Color(0xFF23A6B7)),
                        ),
                          SizedBox(width: 12.w),
                        GestureDetector(
                          onTap: _showExteriorPolishingSheet,
                          child: _serviceCard('Exterior Polishing', Icons.car_repair, color: Color(0xFF23A6B7)),
                        ),
                      ],
                    ),
                    ),
                    SizedBox(height: 32.h),
                    // Customized Packages section
                    Text('Customized Packages', style: TextStyle(fontSize: 20.sp, fontWeight: FontWeight.bold)),
                    SizedBox(height: 16.h),
                    StreamBuilder<QuerySnapshot>(
                        stream: FirebaseFirestore.instance.collection('packages').orderBy('createdAt', descending: true).snapshots(),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState == ConnectionState.waiting) {
                            return Center(child: CircularProgressIndicator());
                          }
                          if (snapshot.hasError) {
                            return Center(child: Text('Error loading packages'));
                          }
                          final docs = snapshot.data?.docs ?? [];
                          if (docs.isEmpty) {
                            return Center(child: Text('No packages available'));
                          }
                          return SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: docs.asMap().entries.map((entry) {
                                final doc = entry.value;
                                final data = doc.data() as Map<String, dynamic>?;
                                final name = data?['name'] ?? 'Package';
                                final price = data?['price']?.toString() ?? '0.0';
                                final desc = data?['description'] ?? 'No description';
                                final features = List<String>.from(data?['features'] ?? []);
                                
                                return Padding(
                                  padding: EdgeInsets.only(right: 12.w),
                                  child: SizedBox(
                                    width: 240.w, // Back to original width
                                    child: _packageCard(
                                      title: name,
                                      price: '\$$price',
                                      desc: desc,
                                      features: features,
                                      buttonText: 'Get Clean!',
                                      userId: _userId,
                                      packageId: doc.id,
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          );
                        },
                    ),
                    SizedBox(height: 32.h),
                    SizedBox(height: 100.h), // Add extra space for bottom nav bar
                  ],
                ),
              ),
            ),
          ),
          if (_showBottomNav)
            Positioned(
              left: 19.w,
              right: 19.w,
              bottom: 8.h,
              child: BottomNavBar(
                selectedIndex: 0, // Always show home as selected
                onItemTapped: (index) {
                  if (index == 0) {
                    // Already on home
                  } else if (index == 1) {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(builder: (context) => MessageView(isAdmin: widget.isAdmin)),
                    );
                  } else if (index == 2) {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => NotificationView(isAdmin: widget.isAdmin)),
                    );
                  } else if (index == 3) {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(builder: (context) => UserProfileView(isAdmin: widget.isAdmin)),
                    );
                  }
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _serviceCard(String title, IconData icon, {Color color = const Color(0xFF23A6B7)}) {
    return Container(
      width: 105.86.w,
      height: 105.h,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16.r),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: Colors.white, size: 32.sp),
          SizedBox(height: 8.h),
          Text(
            title,
            style: TextStyle(color: Colors.white, fontSize: 12.sp),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _packageCard({
    required String title,
    required String price,
    required String desc,
    required List<String> features,
    required String buttonText,
    String? userId,
    String? packageId,
  }) {
    return Container(
      margin: EdgeInsets.only(bottom: 16.h), // Increased bottom margin for better separation
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: Color(0xFF23A6B7), width: 1.w),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16.sp)),
          SizedBox(height: 8.h),
          Text(price, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 22.sp, color: Color(0xFF23A6B7))),
          SizedBox(height: 4.h),
          Text(desc, style: TextStyle(fontSize: 12.sp, color: Colors.black54)),
          Divider(height: 24.h),
          
          // Features Section
          if (features.isNotEmpty) ...[
            Text('Features:', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.sp, color: Colors.black87)),
            SizedBox(height: 8.h),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: features.map((feature) => Padding(
              padding: EdgeInsets.only(bottom: 4.h),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                    Icon(Icons.check_circle, color: Colors.green, size: 16.sp),
              SizedBox(width: 6.w),
                  Expanded(
                    child: Text(
                      feature, 
                        style: TextStyle(fontSize: 12.sp, color: Colors.black),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 2,
                    ),
                  ),
                ],
              ),
            )).toList(),
          ),
          SizedBox(height: 12.h),
          ],
          SizedBox(height: 20.h), // Increased spacing before button
          // Add spacing around the button
          Container(
            margin: EdgeInsets.symmetric(vertical: 8.h),
            child: SizedBox(
            width: double.infinity,
            height: 36.h,
            child: ElevatedButton(
              onPressed: () async {
                if (_userId != null) {
                  try {
                    // Create a subscription record for this package
                    await _createPackageSubscription(packageId!, title);
                    
                    // Navigate to booking details
                    if (mounted) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => BookDetailsPck(
                        packageName: title,
                        packagePrice: price,
                        packageDescription: desc,
                        packageFeatures: features,
                        packageId: packageId,
                      ),
                    ),
                  );
                    }
                  } catch (e) {
                    print('Error creating package subscription: $e');
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Error subscribing to package: $e')),
                      );
                    }
                  }
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('User not logged in')),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF23A6B7),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20.r),
                ),
                elevation: 0,
              ),
              child: Text(buttonText, style: TextStyle(color: Colors.white)),
            ),
            ),
          ),
        ],
      ),
    );
  }
}

class OngoingServiceSheet extends StatelessWidget {
  final VoidCallback? onCancelSubscription;
  final VoidCallback? onPauseResumeSubscription;
  final Function(String?)? onViewInvoice;
  final String subscriptionStatus;
  final String? userId;
  
  const OngoingServiceSheet({
    super.key,
    this.onCancelSubscription,
    this.onPauseResumeSubscription,
    this.onViewInvoice,
    required this.subscriptionStatus,
    this.userId,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        width: 415.w,
        height: 458.h,
        margin: EdgeInsets.only(left: 8.w, right: 8.w, top: 24.h, bottom: 8.h), // Small bottom margin
        decoration: BoxDecoration(
          color: Colors.transparent, // Make outer container transparent
        ),
        child: Column(
          mainAxisSize: MainAxisSize.max,
          children: [
            // Orange header with rounded top corners and indicator inside
            Container(
              decoration: BoxDecoration(
                color: const Color(0xFFE86B2A),
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(28.r),
                  topRight: Radius.circular(28.r),
                ),
              ),
              width: double.infinity,
              padding: EdgeInsets.symmetric(vertical: 18.h),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    margin: EdgeInsets.only(bottom: 8.h),
                    width: 48.w,
                    height: 3.h, // Reduced thickness
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(3.r),
                    ),
                  ),
                  SizedBox(height: 10.h),
                  Center(
                    child: Text(
                      '1x Cleaning Per week',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14.sp,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Blue section with rounded bottom corners only
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF23A6B7),
                  borderRadius: BorderRadius.only(
                    bottomLeft: Radius.circular(28.r),
                    bottomRight: Radius.circular(28.r),
                  ),
                ),
                width: double.infinity,
                padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 18.h),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Column(
                            children: [
                              Icon(Icons.access_time, color: Colors.white, size: 16.sp),
                              Container(
                                width: 1.w,
                                height: 12.h,
                                color: Colors.white,
                                margin: EdgeInsets.symmetric(vertical: 4.h),
                              ),
                              Icon(Icons.calendar_today, color: Colors.white, size: 17.sp),
                            ],
                          ),
                          SizedBox(width: 12.w),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Midnight | 11 Pm - 5 Am', style: TextStyle(color: Colors.white, fontSize: 14.sp)),
                              SizedBox(height: 16.h),
                              Text('Starting Date : 17/02/2020', style: TextStyle(color: Colors.white, fontSize: 14.sp)),
                            ],
                          ),
                        ],
                      ),
                      SizedBox(height: 18.h),
                      Row(
                        children: [
                          Text('Auto Renew', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14.sp)),
                          const Spacer(),
                          Transform.scale(
                            scale: 0.75,
                            child: Switch(
                              value: true,
                              onChanged: (v) {},
                              activeColor: Colors.white, // Thumb color
                              activeTrackColor: Color(0xFFB9FF1A), // Bright green track
                              inactiveThumbColor: Colors.white,
                              inactiveTrackColor: Colors.white24,
                              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        'Auto new is on for your packages your package will be renewed automatically.',
                        style: TextStyle(color: Colors.white, fontSize: 14.sp),
                      ),
                      SizedBox(height: 18.h),
                      SizedBox(
                        width: 303.w,
                        height: 40.h,
                        child: ElevatedButton(
                          onPressed: () async {
                            print('View Invoice button pressed');
                            // Get current user's subscription ID first
                            String? subscriptionId;
                            if (userId != null) {
                              try {
                                print('Fetching subscription ID for user: $userId');
                                final userDoc = await FirebaseFirestore.instance
                                    .collection('users')
                                    .doc(userId)
                                    .get();
                                if (userDoc.exists) {
                                  subscriptionId = userDoc.data()?['subscriptionId'];
                                  print('Found subscription ID: $subscriptionId');
                                } else {
                                  print('User document does not exist');
                                }
                              } catch (e) {
                                print('Error getting subscription ID: $e');
                              }
                            } else {
                              print('userId is null');
                            }
                            
                            print('About to close bottom sheet and call onViewInvoice with: $subscriptionId');
                            // Close bottom sheet first
                            Navigator.pop(context);
                            
                            // Call the callback to handle navigation
                            if (onViewInvoice != null) {
                              print('Calling onViewInvoice callback');
                              onViewInvoice!(subscriptionId);
                            } else {
                              print('onViewInvoice callback is null');
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Color(0xFFE86B2A),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24.r),
                            ),
                            elevation: 0,
                            padding: EdgeInsets.zero,
                          ),
                          child: Text('View Invoice', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14.sp)),
                        ),
                      ),
                      SizedBox(height: 10.h),
                      SizedBox(
                        width: 303.w,
                        height: 40.h,
                        child: OutlinedButton(
                          onPressed: () {
                            Navigator.pop(context); // Close bottom sheet
                            onCancelSubscription?.call(); // Call the cancel function
                          },
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: Color(0xFFE86B2A)),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24.r),
                            ),
                            padding: EdgeInsets.zero,
                          ),
                          child: Text('Cancel subscription', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14.sp)),
                        ),
                      ),
                      SizedBox(height: 10.h),
                      SizedBox(
                        width: 303.w,
                        height: 40.h,
                        child: OutlinedButton(
                          onPressed: () {
                            Navigator.pop(context); // Close bottom sheet
                            onPauseResumeSubscription?.call(); // Call the pause function
                          },
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: Color(0xFFE86B2A)),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24.r),
                            ),
                            padding: EdgeInsets.zero,
                          ),
                          child: Text(
                            subscriptionStatus == 'active' ? 'Pause subscription' : 'Resume subscription',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14.sp),
                          ),
                        ),
                      ),
                      SizedBox(height: 8.h),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class InOutWashSheet extends StatelessWidget {
  final String userId;
  
  const InOutWashSheet({super.key, required this.userId});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        width: 370.w,
        margin: EdgeInsets.only(left: 8.w, right: 8.w, top: 24.h, bottom: 8.h),
        decoration: BoxDecoration(
          color: Color(0xFF23A6B7),
          borderRadius: BorderRadius.circular(28.r),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Small white indicator
            Container(
              margin: EdgeInsets.only(top: 12.h, bottom: 10.h),
              width: 48.w,
              height: 3.h,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(3.r),
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              'In & Out Wash',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 22.sp,
              ),
            ),
            SizedBox(height: 10.h),
            Text(
              'Package Details are the following',
              style: TextStyle(
                color: Colors.white,
                fontSize: 15.sp,
              ),
            ),
            SizedBox(height: 18.h),
            Wrap(
              spacing: 12.w,
              runSpacing: 12.h,
              alignment: WrapAlignment.center,
              children: const [
                _InOutWashChip(text: 'windows cleaning'),
                _InOutWashChip(text: 'Air freshner'),
                _InOutWashChip(text: 'Paper Floor Mats'),
                _InOutWashChip(text: 'Wheel & Rim Shining'),
                _InOutWashChip(text: 'Interior cleaning'),
                _InOutWashChip(text: 'Foam wash'),
              ],
            ),
            SizedBox(height: 32.h),
            SizedBox(
              width: 270.w,
              height: 44.h,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => BookDetailsPck(
                        packageName: 'In & Out Wash',
                        packagePrice: '\$25.00',
                        packageDescription: 'Complete car wash service including interior and exterior cleaning',
                        packageFeatures: ['Exterior Wash', 'Interior Vacuum', 'Window Cleaning', 'Tire Shining', 'Air Freshener', 'Paper Floor Mats'],
                        packageId: 'in_out_wash_one_time',
                      ),
                    ),
                  );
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
            SizedBox(height: 24.h),
          ],
        ),
      ),
    );
  }
}

class _InOutWashChip extends StatelessWidget {
  final String text;
  const _InOutWashChip({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: Colors.transparent,
        border: Border.all(color: Colors.white, width: 1.w),
        borderRadius: BorderRadius.circular(20.r),
      ),
      child: Text(
        text,
        style: TextStyle(color: Colors.white, fontSize: 14.sp),
      ),
    );
  }
}

class InteriorDeepCleaningSheet extends StatelessWidget {
  final String userId;
  
  const InteriorDeepCleaningSheet({super.key, required this.userId});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        width: 370.w,
        margin: EdgeInsets.only(left: 8.w, right: 8.w, top: 24.h, bottom: 8.h),
        decoration: BoxDecoration(
          color: Color(0xFF23A6B7),
          borderRadius: BorderRadius.circular(28.r),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Small white indicator
            Container(
              margin: EdgeInsets.only(top: 12.h, bottom: 10.h),
              width: 48.w,
              height: 3.h,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(3.r),
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              'Interior Deep Cleaning',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 22.sp,
              ),
            ),
            SizedBox(height: 10.h),
            Text(
              'Package Details are the following',
              style: TextStyle(
                color: Colors.white,
                fontSize: 15.sp,
              ),
            ),
            SizedBox(height: 18.h),
            Wrap(
              spacing: 12.w,
              runSpacing: 12.h,
              alignment: WrapAlignment.center,
              children: const [
                _InteriorDeepCleaningChip(text: 'Seat Cleaning'),
                _InteriorDeepCleaningChip(text: 'Dashboard Cleaning'),
                _InteriorDeepCleaningChip(text: 'Carpet & Upholstery'),
                _InteriorDeepCleaningChip(text: 'Air Vent Cleaning'),
                _InteriorDeepCleaningChip(text: 'Door Panel Cleaning'),
                _InteriorDeepCleaningChip(text: 'Trunk Cleaning'),
              ],
            ),
            SizedBox(height: 32.h),
            SizedBox(
              width: 270.w,
              height: 44.h,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => BookDetailsPck(
                        packageName: 'Interior Deep Cleaning',
                        packagePrice: '\$35.00',
                        packageDescription: 'Comprehensive interior cleaning service for your vehicle',
                        packageFeatures: ['Seat Cleaning', 'Dashboard Cleaning', 'Carpet & Upholstery', 'Air Vent Cleaning', 'Door Panel Cleaning', 'Trunk Cleaning'],
                        packageId: 'interior_deep_cleaning_one_time',
                      ),
                    ),
                  );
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
            SizedBox(height: 24.h),
          ],
        ),
      ),
    );
  }
}

class _InteriorDeepCleaningChip extends StatelessWidget {
  final String text;
  const _InteriorDeepCleaningChip({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: Colors.transparent,
        border: Border.all(color: Colors.white, width: 1.w),
        borderRadius: BorderRadius.circular(20.r),
      ),
      child: Text(
        text,
        style: TextStyle(color: Colors.white, fontSize: 14.sp),
      ),
    );
  }
}

class ExteriorPolishingSheet extends StatelessWidget {
  final String userId;
  
  const ExteriorPolishingSheet({super.key, required this.userId});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        width: 370.w,
        margin: EdgeInsets.only(left: 8.w, right: 8.w, top: 24.h, bottom: 8.h),
        decoration: BoxDecoration(
          color: Color(0xFF23A6B7),
          borderRadius: BorderRadius.circular(28.r),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Small white indicator
            Container(
              margin: EdgeInsets.only(top: 12.h, bottom: 10.h),
              width: 48.w,
              height: 3.h,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(3.r),
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              'Exterior Polishing',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 22.sp,
              ),
            ),
            SizedBox(height: 10.h),
            Text(
              'Package Details are the following',
              style: TextStyle(
                color: Colors.white,
                fontSize: 15.sp,
              ),
            ),
            SizedBox(height: 18.h),
            Wrap(
              spacing: 12.w,
              runSpacing: 12.h,
              alignment: WrapAlignment.center,
              children: const [
                _ExteriorPolishingChip(text: 'Paint Protection'),
                _ExteriorPolishingChip(text: 'Wax Application'),
                _ExteriorPolishingChip(text: 'Scratch Removal'),
                _ExteriorPolishingChip(text: 'Headlight Restoration'),
                _ExteriorPolishingChip(text: 'Tire Shining'),
                _ExteriorPolishingChip(text: 'Chrome Polishing'),
              ],
            ),
            SizedBox(height: 32.h),
            SizedBox(
              width: 270.w,
              height: 44.h,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => BookDetailsPck(
                        packageName: 'Exterior Polishing',
                        packagePrice: '\$45.00',
                        packageDescription: 'Professional exterior polishing and protection service',
                        packageFeatures: ['Paint Protection', 'Wax Application', 'Scratch Removal', 'Headlight Restoration', 'Tire Shining', 'Chrome Polishing'],
                        packageId: 'exterior_polishing_one_time',
                      ),
                    ),
                  );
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
            SizedBox(height: 24.h),
          ],
        ),
      ),
    );
  }
}

class _ExteriorPolishingChip extends StatelessWidget {
  final String text;
  const _ExteriorPolishingChip({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: Colors.transparent,
        border: Border.all(color: Colors.white, width: 1.w),
        borderRadius: BorderRadius.circular(20.r),
      ),
      child: Text(
        text,
        style: TextStyle(color: Colors.white, fontSize: 14.sp),
      ),
    );
  }
}
