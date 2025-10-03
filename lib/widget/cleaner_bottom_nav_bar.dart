import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class CleanerBottomNavBar extends StatelessWidget {
  final int selectedIndex;
  final Function(int) onItemTapped;

  const CleanerBottomNavBar({
    super.key,
    this.selectedIndex = 0,
    required this.onItemTapped,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56.h,
      margin: EdgeInsets.only(bottom: 0.h, left: 0.w, right: 0.w),
      padding: EdgeInsets.symmetric(horizontal: 12.w),
      decoration: BoxDecoration(
        color: const Color(0xFF23A6B7),
        borderRadius: BorderRadius.circular(40.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 8.r,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _navIcon(Icons.dashboard, 0, 'Dashboard'),
          _navIcon(Icons.work, 1, 'Jobs'),
          _navIcon(Icons.mail_outline, 2, 'Messages'),
          _navIcon(Icons.inventory, 3, 'Inventory'),
          _navIcon(Icons.person_outline, 4, 'Profile'),
        ],
      ),
    );
  }

  Widget _navIcon(IconData icon, int index, String label) {
    final isSelected = selectedIndex == index;
    Widget iconWidget = Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          icon,
          color: isSelected ? Colors.orange : Colors.white,
          size: 18.w,
        ),
        SizedBox(height: 1.h),
        Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.orange : Colors.white,
            fontSize: 9.sp,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ],
    );
    
    if (isSelected) {
      iconWidget = Container(
        width: 56.w,
        height: 40.w,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.transparent,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Color(0xFFF16726).withOpacity(0.45),
              blurRadius: 16,
              spreadRadius: 1,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: Color(0xFFF16726),
              size: 18.w,
            ),
            SizedBox(height: 1.h),
            Text(
              label,
              style: TextStyle(
                color: Color(0xFFF16726),
                fontSize: 9.sp,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      );
    }
    
    return Expanded(
      child: IconButton(
        icon: iconWidget,
        onPressed: () => onItemTapped(index),
        splashRadius: 24.w,
      ),
    );
  }
} 