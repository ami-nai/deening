import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/theme/app_colors.dart';

/// Home top bar: logo, app name with the current month, and the menu.
class HomeHeader extends StatelessWidget {
  final String monthLabel;
  final VoidCallback? onLogout;

  const HomeHeader({super.key, required this.monthLabel, this.onLogout});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Row(
        children: [
          SizedBox(
            width: 40,
            height: 40,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.cardBorder),
                ),
                padding: const EdgeInsets.all(6),
                child: SvgPicture.asset(
                  'assets/logos/kaba3.svg',
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
          Expanded(
            child: Column(
              children: [
                const Text(
                  'Deening',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: AppColors.ink,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  monthLabel,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 40,
            height: 40,
            child: Align(
              alignment: Alignment.centerRight,
              child: PopupMenuButton<String>(
                enabled: onLogout != null,
                tooltip: 'Menu',
                offset: const Offset(0, 44),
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
                    child: Text('Location'),
                  ),
                  PopupMenuItem<String>(
                    value: 'logout',
                    child: Row(
                      children: [
                        Icon(Icons.logout_rounded,
                            size: 18, color: AppColors.ink),
                        SizedBox(width: 10),
                        Text(
                          'Log out',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: AppColors.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                child: Material(
                  color: AppColors.ink,
                  shape: const CircleBorder(),
                  child: SizedBox(
                    width: 34,
                    height: 34,
                    child: Icon(
                      Icons.menu_rounded,
                      color: onLogout == null ? Colors.white54 : Colors.white,
                      size: 18,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
