import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_fonts.dart';

/// Home top bar over the sky: the wordmark and the menu.
class HomeHeader extends StatelessWidget {
  final VoidCallback? onLogout;

  /// Text and icon colour, from the sky behind.
  final Color ink;

  const HomeHeader({super.key, required this.ink, this.onLogout});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          'Deening',
          style: TextStyle(
            fontFamily: AppFonts.display,
            fontSize: 22,
            fontWeight: FontWeight.w500,
            color: ink,
            letterSpacing: 0.2,
          ),
        ),
        const Spacer(),
        PopupMenuButton<String>(
          enabled: onLogout != null,
          tooltip: 'Menu',
          offset: const Offset(0, 48),
          color: Colors.white,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: AppColors.cardBorder),
          ),
          onSelected: (value) {
            if (value == 'logout') onLogout?.call();
            if (value == 'location') context.push('/location');
          },
          itemBuilder: (context) => const [
            PopupMenuItem<String>(
              value: 'location',
              child: _MenuRow(icon: Icons.place_outlined, label: 'Location'),
            ),
            PopupMenuItem<String>(
              value: 'logout',
              child: _MenuRow(icon: Icons.logout_rounded, label: 'Log out'),
            ),
          ],
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: ink.withValues(alpha: 0.10),
              border: Border.all(color: ink.withValues(alpha: 0.22)),
            ),
            child: Icon(
              Icons.menu_rounded,
              size: 19,
              color: ink.withValues(alpha: onLogout == null ? 0.4 : 1),
            ),
          ),
        ),
      ],
    );
  }
}

class _MenuRow extends StatelessWidget {
  final IconData icon;
  final String label;

  const _MenuRow({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.ink),
        const SizedBox(width: 10),
        Text(
          label,
          style: const TextStyle(
            fontFamily: AppFonts.text,
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: AppColors.ink,
          ),
        ),
      ],
    );
  }
}
