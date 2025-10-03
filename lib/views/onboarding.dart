import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'login_view.dart';

class OnboardingScreen extends StatefulWidget {
  final VoidCallback? onComplete;
  
  const OnboardingScreen({super.key, this.onComplete});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  final List<OnboardingPage> _pages = [
    OnboardingPage(
      title: "Become a Cleaner Today",
      description: "Become a cleaner today and work at different scales.",
      backgroundImage: 'assets/images/Onboarding_1.png',
    ),
    OnboardingPage(
      title: "Always there: more than 1000 Cleaning Jobs",
      description: "Always there: more than 1000 Cleaning Jobs",
      backgroundImage: 'assets/images/Onboarding_2.png',
    ),
    OnboardingPage(
      title: "Earn for Cleaning, maintenance and Polish",
      description: "Earn for Cleaning, maintenance and Polish",
      backgroundImage: 'assets/images/Onboarding_3.png',
    ),
    OnboardingPage(
      title: "Simpler Jobs easy to Earn",
      description: "Simpler Jobs easy to Earn",
      backgroundImage: 'assets/images/Onboarding_1.png',
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _nextPage() {
    if (_currentPage < _pages.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } else {
      _navigateToLogin();
    }
  }

  void _skipToLogin() {
    _navigateToLogin();
  }

  void _navigateToLogin() {
    // Call the onComplete callback if provided
    widget.onComplete?.call();
    
    // Navigate to login screen
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => const LoginView(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(
            opacity: animation,
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 500),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // PageView for onboarding pages
          PageView.builder(
            controller: _pageController,
            onPageChanged: (index) {
              setState(() {
                _currentPage = index;
              });
            },
            itemCount: _pages.length,
            itemBuilder: (context, index) {
              return _buildOnboardingPage(_pages[index]);
            },
          ),
          
                     // Skip button at bottom left
           Positioned(
             bottom: 50.h,
             left: 32.w,
             child: TextButton(
               onPressed: _skipToLogin,
               child: Text(
                 'Skip',
                 style: TextStyle(
                   color: Colors.white,
                   fontSize: 16.sp,
                   fontWeight: FontWeight.w500,
                 ),
               ),
             ),
           ),
          
                     // Bottom navigation section with dots and next button
           Positioned(
             bottom: 50.h,
             right: 32.w,
             child: Row(
               children: [
                 // Progress dots
                 Row(
                   children: List.generate(
                     _pages.length,
                     (index) => Container(
                       margin: EdgeInsets.symmetric(horizontal: 4.w),
                       width: _currentPage == index ? 12.w : 8.w,
                       height: 8.h,
                       decoration: BoxDecoration(
                         shape: BoxShape.circle,
                         color: Colors.white,
                       ),
                     ),
                   ),
                 ),
                 
                 SizedBox(width: 20.w),
                 
                 // Next button
                 Container(
                   width: 56.w,
                   height: 56.w,
                   decoration: BoxDecoration(
                     shape: BoxShape.circle,
                     color: Colors.white,
                     boxShadow: [
                       BoxShadow(
                         color: Colors.black.withValues(alpha: 0.2),
                         blurRadius: 10.r,
                         spreadRadius: 2.r,
                       ),
                     ],
                   ),
                   child: Material(
                     color: Colors.transparent,
                     child: InkWell(
                       onTap: _nextPage,
                       borderRadius: BorderRadius.circular(28.w),
                       child: Icon(
                         Icons.arrow_forward,
                         color: const Color(0xFF23A6B7),
                         size: 28.w,
                       ),
                     ),
                   ),
                 ),
               ],
             ),
           ),
        ],
      ),
    );
  }

  Widget _buildOnboardingPage(OnboardingPage page) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: BoxDecoration(
        image: DecorationImage(
          image: AssetImage(page.backgroundImage),
          fit: BoxFit.cover,
        ),
      ),
      child: Container(
                 decoration: BoxDecoration(
           gradient: LinearGradient(
             begin: Alignment.topCenter,
             end: Alignment.bottomCenter,
             colors: [
               const Color(0xFFD2691E).withValues(alpha: 0.8), // Warm orange-red at top (60% opacity)
               const Color(0xFF4682B4).withValues(alpha: 0.8), // Teal-blue in middle (50% opacity)
               const Color(0xFF87CEEB).withValues(alpha: 0.8), // Light sky blue at bottom (40% opacity)
             ],
             stops: const [0.0, 0.5, 1.0],
           ),
         ),
                 child: SafeArea(
           child: Column(
             children: [
               // Spacer to push content down
               SizedBox(height: 300.h),
               
               // Content section
               Container(
                 padding: EdgeInsets.symmetric(horizontal: 32.w),
                 child: Column(
                   children: [
                     // Title
                     Text(
                       page.title,
                       style: TextStyle(
                         fontSize: 32.sp,
                         fontWeight: FontWeight.bold,
                         color: Colors.white,
                         height: 1.2,
                         shadows: [
                           Shadow(
                             color: Colors.black.withValues(alpha: 0.5),
                             offset: const Offset(0, 2),
                             blurRadius: 4,
                           ),
                         ],
                       ),
                       textAlign: TextAlign.left,
                     ),
                     
                     SizedBox(height: 16.h),
                     
                     // Description
                     Text(
                       page.description,
                       style: TextStyle(
                         fontSize: 18.sp,
                         color: Colors.white.withValues(alpha: 0.9),
                         height: 1.4,
                         shadows: [
                           Shadow(
                             color: Colors.black.withValues(alpha: 0.3),
                             offset: const Offset(0, 1),
                             blurRadius: 2,
                           ),
                         ],
                       ),
                       textAlign: TextAlign.left,
                     ),
                   ],
                 ),
               ),
               
               // Bottom spacer for navigation
               SizedBox(height: 200.h),
             ],
           ),
         ),
      ),
    );
  }
}

class OnboardingPage {
  final String title;
  final String description;
  final String backgroundImage;

  OnboardingPage({
    required this.title,
    required this.description,
    required this.backgroundImage,
  });
}
