import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Small top-left back button that returns to the home screen.
class PrayerBackButton extends StatelessWidget {
  final Color color;

  const PrayerBackButton({super.key, required this.color});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Align(
        alignment: Alignment.topLeft,
        child: Padding(
          padding: const EdgeInsets.only(left: 8, top: 4),
          child: IconButton(
            icon: Icon(Icons.arrow_back_ios_new, color: color, size: 20),
            onPressed: () => context.go('/home'),
            tooltip: 'Back to home',
          ),
        ),
      ),
    );
  }
}