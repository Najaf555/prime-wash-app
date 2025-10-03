import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:rive/rive.dart';
import 'dart:async';
import 'login_view.dart';
import 'onboarding.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late RiveAnimationController _waterFillController;
  late AnimationController _textController;
  late Animation<double> _textOpacityAnimation;
  late Animation<double> _textScaleAnimation;
  
  bool _showText = false;
  bool _isWaterFillComplete = false;

  @override
  void initState() {
    super.initState();
    _initializeAnimations();
    _startAnimationSequence();
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  void _initializeAnimations() {
    // Text animation controller
    _textController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );

    // Text opacity animation
    _textOpacityAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _textController,
      curve: Curves.easeIn,
    ));

    // Text scale animation
    _textScaleAnimation = Tween<double>(
      begin: 0.8,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _textController,
      curve: Curves.elasticOut,
    ));
  }

  void _startAnimationSequence() async {
    print('🚿 Starting Rive water fill animation...');
    
    // Wait for Rive animation to complete (it will be controlled by the Rive file)
    await Future.delayed(const Duration(milliseconds: 2000));
    print('✅ Rive water fill animation completed');
    
    if (mounted) {
      setState(() {
        _isWaterFillComplete = true;
        _showText = true;
      });
      
      // Start text animation
      await _textController.forward();
      print('✅ Text animation completed');
      
      // Wait for text animation to complete, then navigate
      await Future.delayed(const Duration(milliseconds: 1000));
      print('🔄 Navigating to next screen...');
      
      if (mounted) {
        // Navigate to next screen
        _navigateToNextScreen();
      }
    }
  }

  void _navigateToNextScreen() {
    // Navigate to onboarding screen
    // The main.dart AuthGate will handle the flow: Onboarding → Login
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => const OnboardingScreen(),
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

  void _onRiveInit(Artboard artboard) {
    // Get the water fill animation controller
    final controller = StateMachineController.fromArtboard(artboard, 'WaterFill');
    if (controller != null) {
      artboard.addController(controller);
      _waterFillController = controller;
      
      // Start the water fill animation
      _waterFillController.isActive = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
            width: double.infinity,
            height: double.infinity,
            decoration: const BoxDecoration(
          color: Color(0xFFEAF6F8), // light blue background
            ),
            child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
                children: [
              // Rive water fill animation
                  Container(
                width: 200.w,
                height: 200.w,
                child: RiveAnimation.asset(
                  'assets/animations/water_fill.riv',
                  onInit: _onRiveInit,
                  fit: BoxFit.contain,
                ),
              ),
              
              SizedBox(height: 24.h),
              
              // Water fill progress indicator
              if (_isWaterFillComplete)
                Container(
                  width: 120.w,
                  height: 4.h,
                  decoration: BoxDecoration(
                    color: const Color(0xFF23A6B7),
                    borderRadius: BorderRadius.circular(2.r),
                  ),
                )
              else
                Container(
                  width: 120.w,
                  height: 4.h,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2.r),
                  ),
                ),
              
              SizedBox(height: 16.h),
              
              // Animated Prime Wash text
              if (_showText)
                AnimatedBuilder(
                  animation: _textController,
                  builder: (context, child) {
                    return Opacity(
                      opacity: _textOpacityAnimation.value,
                      child: Transform.scale(
                        scale: _textScaleAnimation.value,
                        child: Text(
                          'Prime Wash',
                          style: TextStyle(
                            fontSize: 32.sp,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF23A6B7),
                            letterSpacing: 1.2,
                          ),
                        ),
                      ),
                    );
                  },
                  ),
                ],
              ),
            ),
      ),
    );
  }
}


