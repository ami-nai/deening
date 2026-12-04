import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/text_styles.dart';
import 'auth_icons.dart';

// Auth screens keep their own near-black/muted pair, distinct from the
// warmer app ink used by home and stats.
const _authInk = Color(0xFF0B0B0C);
const _authMuted = Color(0xFF8D949E);

/// Shared frame for the authentication screens: a bordered card with the
/// title, form body, primary action, and a footer link.
class AuthShell extends StatelessWidget {
  final String title;
  final Widget body;
  final Widget action;
  final Widget footer;

  const AuthShell({
    required this.title,
    required this.body,
    required this.action,
    required this.footer,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: Container(
            margin: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: AppColors.frame),
              borderRadius: BorderRadius.circular(28),
            ),
            child: Stack(
              children: [
                const Positioned.fill(child: _Sparkles()),
                SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 44, 24, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          title,
                          maxLines: 1,
                          style: TextStyles.displaySmall.copyWith(
                            color: _authInk,
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.8,
                          ),
                        ),
                      ),
                      const SizedBox(height: 28),
                      body,
                      const SizedBox(height: 24),
                      Center(child: action),
                      const SizedBox(height: 20),
                      footer,
                    ],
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

/// Faint star marks scattered behind the form, echoing the reference layout.
class _Sparkles extends StatelessWidget {
  const _Sparkles();

  static const List<Alignment> _spots = [
    Alignment(-0.05, -0.92),
    Alignment(0.72, -0.70),
    Alignment(-0.72, -0.34),
    Alignment(0.66, 0.10),
    Alignment(-0.80, 0.44),
    Alignment(0.34, 0.66),
    Alignment(-0.12, 0.92),
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Stack(
          children: [
            for (final spot in _spots)
              Align(
                alignment: spot,
                child: Icon(
                  Icons.star_border_rounded,
                  size: 11,
                  color: Colors.black.withValues(alpha: 0.28),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Primary action for the auth screens: a black circular button with a
/// play glyph, as in the reference design.
class AuthCircleButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final bool isLoading;
  final String semanticLabel;

  const AuthCircleButton({
    required this.onPressed,
    required this.semanticLabel,
    this.isLoading = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !isLoading;
    return Tooltip(
      message: semanticLabel,
      child: Semantics(
        button: true,
        label: semanticLabel,
        child: Material(
          color: enabled ? _authInk : _authInk.withValues(alpha: 0.45),
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: enabled ? onPressed : null,
            child: SizedBox(
              width: 62,
              height: 62,
              child: isLoading
                  ? const Padding(
                      padding: EdgeInsets.all(20),
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : Center(
                      child: SvgPicture.asset(
                        AuthIcons.send,
                        height: 26,
                        colorFilter: const ColorFilter.mode(
                          Colors.white,
                          BlendMode.srcIn,
                        ),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "Already have an account? Login" style footer line.
class AuthFooterLink extends StatelessWidget {
  final String prompt;
  final String action;
  final VoidCallback onTap;

  const AuthFooterLink({
    required this.prompt,
    required this.action,
    required this.onTap,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            prompt,
            style: const TextStyle(
              fontSize: 11,
              color: _authMuted,
              fontWeight: FontWeight.w400,
            ),
          ),
          GestureDetector(
            onTap: onTap,
            child: Text(
              action,
              style: const TextStyle(
                fontSize: 11,
                color: _authInk,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
