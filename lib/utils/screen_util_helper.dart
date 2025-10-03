import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class ScreenUtilHelper {
  static Widget init({required Widget child}) {
    return ScreenUtilInit(
      designSize: const Size(375, 812), // Adjust as needed
      minTextAdapt: true,
      splitScreenMode: true,
      builder: (context, widget) => child,
    );
  }
} 