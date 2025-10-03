import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../widget/bottom_nav_bar.dart';
import 'home_view.dart';
import 'message_view.dart';
import 'notification_view.dart';
import 'user_profile.dart';
import 'job_management.dart';
import 'reviews_view.dart';
import 'inventory_view.dart';

class DashboardView extends StatefulWidget {
  final int selectedIndex;
  final bool isAdmin;
  const DashboardView({super.key, this.selectedIndex = 3, this.isAdmin = false});

  @override
  State<DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends State<DashboardView> {
  bool _sidebarOpen = false;
  late int _selectedIndex;

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.selectedIndex;
  }

  void _setSidebarOpen(bool open) {
    setState(() {
      _sidebarOpen = open;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Scaffold(
          body: _DashboardContent(
            sidebarOpen: _sidebarOpen,
            setSidebarOpen: _setSidebarOpen,
          ),
        ),
        if (!_sidebarOpen)
          Positioned(
            left: 19.w,
            right: 19.w,
            bottom: 8.h,
            child: BottomNavBar(
              selectedIndex: _selectedIndex,
              onItemTapped: (index) {
                setState(() {
                  _selectedIndex = index;
                });
                if (index == 0) {
                  if (widget.isAdmin) {
                    Navigator.pushAndRemoveUntil(
                      context,
                      MaterialPageRoute(builder: (context) => DashboardView(selectedIndex: 0, isAdmin: true)),
                      (route) => false,
                    );
                  } else {
                    Navigator.pushAndRemoveUntil(
                      context,
                      MaterialPageRoute(builder: (context) => const HomeView(isAdmin: false)),
                      (route) => false,
                    );
                  }
                } else if (index == 1) {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (context) => MessageView(isAdmin: widget.isAdmin)),
                  );
                } else if (index == 2) {
                  Navigator.pushReplacement(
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
    );
  }
}

class _DashboardContent extends StatelessWidget {
  final bool sidebarOpen;
  final void Function(bool) setSidebarOpen;
  const _DashboardContent({required this.sidebarOpen, required this.setSidebarOpen});

  Widget _avatarCircle(String text, Color color) {
    return CircleAvatar(
      radius: 14.r,
      backgroundColor: color,
      child: Text(text, style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13.sp)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Scaffold(
          appBar: AppBar(
            backgroundColor: Colors.white,
            elevation: 0,
            leading: IconButton(
              icon: _CustomMenuIcon(),
              onPressed: () => setSidebarOpen(true),
            ),
            title: Text('Dashboard', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 20.sp)),
            actions: [
              Padding(
                padding: EdgeInsets.only(right: 8.w),
                child: Image.asset(
                  'assets/images/imagetop.png',
                  width: 40.w, // Adjust size as needed
                  height: 32.h,
                  fit: BoxFit.contain,
                ),
              ),
            ],
          ),
          backgroundColor: Colors.white,
          body: SingleChildScrollView(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Blue Card
                  GestureDetector(
                    onTap: () {
                      Navigator.push(
                        context,
                                                    MaterialPageRoute(builder: (context) => JobManagementView(isAdmin: true)),
                      );
                    },
                    child: Container(
                      width: double.infinity,
                      padding: EdgeInsets.all(16.w),
                      decoration: BoxDecoration(
                        color: Color(0xFF23A6B7),
                        borderRadius: BorderRadius.circular(20.r),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text('1X Cleaning Per Week', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16.sp)),
                              ),
                              Icon(Icons.push_pin, color: Colors.orange, size: 20.sp),
                              SizedBox(width: 4.w),
                              Text('Pin', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13.sp)),
                            ],
                          ),
                          SizedBox(height: 4.h),
                          Text('Ongoing Task', style: TextStyle(color: Colors.white70, fontSize: 12.sp)),
                          SizedBox(height: 10.h),
                          Row(
                            children: [
                              _avatarCircle('G', Colors.grey),
                              SizedBox(width: 4.w),
                              _avatarCircle('K', Colors.orange),
                              SizedBox(width: 4.w),
                              _avatarCircle('A', Colors.grey),
                              Spacer(),
                            ],
                          ),
                          SizedBox(height: 4.h),
                          Padding(
                            padding: EdgeInsets.symmetric(vertical: 6.h, horizontal: 4.w),
                            child: Row(
                              children: [
                                Text('Task 2/5', style: TextStyle(color: Colors.white, fontSize: 12.sp)),
                                Spacer(),
                                Text('50%', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12.sp)),
                              ],
                            ),
                          ),
                          SizedBox(height: 8.h),
                          // Progress bar
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8.r),
                            child: LinearProgressIndicator(
                              value: 0.5,
                              minHeight: 7.h,
                              backgroundColor: Colors.white24,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.orange),
                            ),
                          ),
                          SizedBox(height: 8.h),
                          Text('Deadline 24 May 2022', style: TextStyle(color: Colors.white, fontSize: 12.sp)),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(height: 18.h),
                  // Task Productivity
                  Text('Task Productivity', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15.sp)),
                  SizedBox(height: 8.h),
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 8.h),
                    child: Image.asset(
                      'assets/images/graphimage.png',
                      width: 297.w,
                      height: 115.h,
                      fit: BoxFit.contain,
                    ),
                  ),
                  SizedBox(height: 18.h),
                  // Recent Tasks
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Your Recent Tasks', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15.sp)),
                      GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (context) => const ReviewsView()),
                          );
                        },
                        child: Text('View All', style: TextStyle(color: Colors.black, fontSize: 12.sp)),
                      ),
                    ],
                  ),
                  SizedBox(height: 8.h),
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(14.w),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16.r),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black12,
                          blurRadius: 8.r,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('One time Wash', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.sp)),
                        Text('Small Car evening', style: TextStyle(color: Colors.black54, fontSize: 12.sp)),
                        Divider(color: Colors.grey.shade300, thickness: 1, height: 16.h),
                        SizedBox(height: 8.h),
                        Row(
                          children: [
                            Icon(Icons.access_time, color: Colors.orange, size: 16.sp),
                            SizedBox(width: 4.w),
                            Text('10:00 - 12:30 am', style: TextStyle(fontSize: 12.sp)),
                            Spacer(),
                            Container(
                              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 4.h),
                              decoration: BoxDecoration(
                                color: Color(0xFF23A6B7),
                                borderRadius: BorderRadius.circular(12.r),
                              ),
                              child: Text('Completed', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12.sp)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (sidebarOpen) ...[
          GestureDetector(
            onTap: () => setSidebarOpen(false),
            child: Container(
              color: Colors.black.withOpacity(0.2),
              width: double.infinity,
              height: double.infinity,
            ),
          ),
          Stack(
            children: [
          AnimatedPositioned(
            duration: Duration(milliseconds: 250),
            left: sidebarOpen ? 0 : -260.w,
            top: 0,
            bottom: 0,
            child: _Sidebar(onClose: () => setSidebarOpen(false)),
              ),
              // Floating close icon
              Positioned(
                top: 90.h, // moved even further down from the top
                left: 260.w - 18.w, // right outside the sidebar
                child: GestureDetector(
                  onTap: () => setSidebarOpen(false),
                  child: Container(
                    width: 32.w,
                    height: 32.w,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8.r), // slightly rounded corners
                      border: Border.all(color: Color(0xFF10162C), width: 1.5), // thinner dark border
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black12,
                          blurRadius: 4,
                        ),
                      ],
                    ),
                    child: Icon(Icons.arrow_back_ios_new_rounded, color: Color(0xFF10162C), size: 14.sp),
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _Sidebar extends StatelessWidget {
  final VoidCallback onClose;
  const _Sidebar({required this.onClose});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 260.w,
      height: MediaQuery.of(context).size.height,
      margin: EdgeInsets.only(top: 48.h), // Increased margin at the top
      decoration: BoxDecoration(
        color: Color(0xFF23A6B7),
        borderRadius: BorderRadius.only(
          topRight: Radius.circular(16.r),
          bottomRight: Radius.circular(0),
        ),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.only(top: 16.h, left: 16.w, right: 16.w, bottom: 8.h),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 22.r,
                    backgroundImage: AssetImage('assets/images/user1.png'),
                  ),
                  SizedBox(width: 12.w),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Helen', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16.sp)),
                      Text('CLEANER', style: TextStyle(color: Colors.white70, fontSize: 12.sp)),
                    ],
                  ),
                  Spacer(),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.w),
              child: Divider(color: Colors.white, thickness: 1.2, height: 16.h),
            ),
            SizedBox(height: 16.h),
            _SidebarItem(
              icon: Icons.dashboard,
              text: 'Dashboard',
              selected: true,
              onTap: onClose,
              color: Color(0xFFF06627),
            ),
            _SidebarItem(
              icon: Icons.assignment,
              text: 'Task management',
              onTap: () {},
            ),
            _SidebarItem(
              icon: Icons.reviews,
              text: 'Reviews',
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const ReviewsView()),
                );
              },
            ),
            _SidebarItem(
              icon: Icons.inventory,
              text: 'Inventory',
              onTap: () {
                Navigator.of(context, rootNavigator: true).push(
                  MaterialPageRoute(builder: (context) => const InventoryView()),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  final IconData icon;
  final String text;
  final bool selected;
  final VoidCallback onTap;
  final Color? color;
  const _SidebarItem({required this.icon, required this.text, required this.onTap, this.selected = false, this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 6.h),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          decoration: selected
              ? BoxDecoration(
                  color: color ?? Colors.white,
                  borderRadius: BorderRadius.circular(8.r),
                )
              : null,
          padding: EdgeInsets.symmetric(vertical: 10.h, horizontal: 12.w),
          child: Row(
            children: [
              Icon(icon, color: selected ? Colors.white : Colors.white, size: 20.sp),
              SizedBox(width: 12.w),
              Text(
                text,
                style: TextStyle(
                  color: selected ? Colors.white : Colors.white,
                  fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                  fontSize: 15.sp,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BarChart extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    // Placeholder bar chart
    return SizedBox(
      height: 80.h,
      child: Column(
        children: [
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _bar(60, Colors.orange),
                _bar(40, Colors.blue),
                _bar(80, Colors.orange),
                _bar(30, Colors.blue),
                _bar(70, Colors.orange),
                _bar(50, Colors.blue),
              ],
            ),
          ),
          SizedBox(height: 8.h),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _legendDot(Colors.orange),
              SizedBox(width: 4.w),
              Text('Completed', style: TextStyle(fontSize: 11.sp)),
              SizedBox(width: 12.w),
              _legendDot(Colors.blue),
              SizedBox(width: 4.w),
              Text('Pending', style: TextStyle(fontSize: 11.sp)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _bar(double height, Color color) {
    return Container(
      width: 14.w,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6.r),
      ),
    );
  }

  Widget _legendDot(Color color) {
    return Container(
      width: 10.w,
      height: 10.w,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
      ),
    );
  }
}

class _CustomMenuIcon extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 28,
      height: 14,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _menuLine(width: 20),
          SizedBox(height: 2),
          _menuLine(width: 14),
          SizedBox(height: 2),
          _menuLine(width: 24),
        ],
      ),
    );
  }

  Widget _menuLine({required double width}) {
    return Container(
      width: width,
      height: 3,
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }
}
