import 'package:flutter/material.dart';

class CustomBottomNav extends StatelessWidget {
  final int selectedIndex;
  final Function(int) onTap;
  const CustomBottomNav({super.key, this.selectedIndex = 0, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 390,
        height: 76,
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        decoration: BoxDecoration(
          color: const Color(0xFF23A6B7),
          borderRadius: BorderRadius.circular(40),
          boxShadow: [
            BoxShadow(
              color: Colors.black12,
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _navIcon(
              icon: Icons.home_outlined,
              index: 0,
              selected: selectedIndex == 0,
              onTap: onTap,
            ),
            _navIcon(
              icon: Icons.mail_outline,
              index: 1,
              selected: selectedIndex == 1,
              onTap: onTap,
            ),
            _notificationIcon(
              selected: selectedIndex == 2,
              onTap: () => onTap(2),
            ),
            _navIcon(
              icon: Icons.person_outline,
              index: 3,
              selected: selectedIndex == 3,
              onTap: onTap,
            ),
          ],
        ),
      ),
    );
  }

  Widget _navIcon({required IconData icon, required int index, required bool selected, required Function(int) onTap}) {
    return GestureDetector(
      onTap: () => onTap(index),
      child: Icon(
        icon,
        color: Colors.white,
        size: 32,
      ),
    );
  }

  Widget _notificationIcon({required bool selected, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.4),
                    blurRadius: 8,
                    spreadRadius: 1,
                    offset: const Offset(0, 2),
                  ),
                ]
              : [],
        ),
        child: Icon(
          Icons.notifications,
          color: selected ? Color(0xFFE86B2A) : Colors.white,
          size: 32,
        ),
      ),
    );
  }
} 