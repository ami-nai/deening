import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/storage/secure_storage.dart';
import '../../../../shared/theme/app_colors.dart';

/// First screen on launch: shows the Deening logo while the stored session
/// is checked, then hands off to home or login.
class SplashScreen extends StatefulWidget {
  final SecureStorage secureStorage;

  const SplashScreen({required this.secureStorage, super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) _decideNext();
    })
    ..forward();

  bool _navigating = false;

  Future<void> _decideNext() async {
    if (_navigating) return;
    _navigating = true;
    final hasToken = await widget.secureStorage.hasAccessToken();
    if (!mounted) return;
    context.go(hasToken ? '/home' : '/login');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.canvasGradientStart, AppColors.canvasGradientEnd],
          ),
        ),
        child: Center(
          child: FadeTransition(
            opacity: CurvedAnimation(
              parent: _controller,
              curve: Curves.easeOut,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SvgPicture.asset(
                  'assets/logos/Deening3.svg',
                  width: 180,
                  fit: BoxFit.contain,
                ),
                const SizedBox(height: 18),
                const Text(
                  'PRAYER TRACKER',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 2.4,
                    color: AppColors.inkMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
