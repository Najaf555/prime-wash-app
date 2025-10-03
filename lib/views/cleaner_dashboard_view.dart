import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../widget/cleaner_bottom_nav_bar.dart';
import 'dashboard_view.dart';
import 'job_management.dart';
import 'inventory_view.dart';
import 'user_profile.dart';
import 'message_view.dart';

class CleanerDashboardView extends StatefulWidget {
  final int selectedIndex;
  const CleanerDashboardView({super.key, this.selectedIndex = 0});

  @override
  State<CleanerDashboardView> createState() => _CleanerDashboardViewState();
}

class _CleanerDashboardViewState extends State<CleanerDashboardView> {
  late int _selectedIndex;

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.selectedIndex;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: Stack(
        children: [
          // Main content
          _buildMainContent(),
          // Bottom navigation
          Positioned(
            left: 19.w,
            right: 19.w,
            bottom: 8.h,
            child: CleanerBottomNavBar(
              selectedIndex: _selectedIndex,
              onItemTapped: (index) {
                setState(() {
                  _selectedIndex = index;
                });
                _navigateToScreen(index);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMainContent() {
    switch (_selectedIndex) {
      case 0:
        return DashboardView(selectedIndex: 0, isAdmin: false);
      case 1:
        return JobManagementView(isAdmin: false);
      case 2:
        return MessageView(isAdmin: false); // Use existing message_view.dart
      case 3:
        return InventoryView();
      case 4:
        return UserProfileView(isAdmin: false, isCleaner: true);
      default:
        return DashboardView(selectedIndex: 0, isAdmin: false);
    }
  }

  void _navigateToScreen(int index) {
    // Navigation logic is handled by the state change above
    // This method can be used for additional navigation logic if needed
  }
} 