import 'package:flutter/material.dart';
import 'dart:ui'; // ADDED: Allows us to read native phone settings

class ThemeController {
  static final ThemeController instance = ThemeController._internal();
  ThemeController._internal();

  final ValueNotifier<ThemeMode> themeMode = ValueNotifier(ThemeMode.system);

  void toggleTheme() {
    // 1. Figure out what the screen is ACTUALLY showing right now
    bool isCurrentlyDark;
    
    if (themeMode.value == ThemeMode.system) {
      // If it's on 'System', peek at the phone's native brightness
      final brightness = PlatformDispatcher.instance.platformBrightness;
      isCurrentlyDark = brightness == Brightness.dark;
    } else {
      // Otherwise, just check our variable
      isCurrentlyDark = themeMode.value == ThemeMode.dark;
    }

    // 2. Instantly flip to the exact opposite
    themeMode.value = isCurrentlyDark ? ThemeMode.light : ThemeMode.dark;
  }
}