import 'package:flutter/material.dart';

import '../../shared/theme/app_colors.dart';
import '../../shared/theme/app_fonts.dart';

/// One choice in a list of choices, checked when it is the one in use.
class ChoiceRow extends StatelessWidget {
  final String name;
  final String detail;

  /// An extra line under the detail, e.g. what is common in the area.
  final String? note;
  final bool selected;
  final VoidCallback? onTap;

  const ChoiceRow({
    super.key,
    required this.name,
    required this.detail,
    this.note,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        fontFamily: AppFonts.text,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detail,
                      style: const TextStyle(
                        fontFamily: AppFonts.text,
                        fontSize: 13,
                        color: AppColors.inkSubtle,
                        height: 1.3,
                      ),
                    ),
                    if (note != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        note!,
                        style: const TextStyle(
                          fontFamily: AppFonts.text,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.ink,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 24,
                child: selected
                    ? const Icon(Icons.check_rounded, color: AppColors.ink)
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One way of doing something, shown with a radio mark; the selected one
/// is the one in use.
class ModeRow extends StatelessWidget {
  final String title;
  final String detail;
  final bool selected;
  final bool busy;
  final VoidCallback? onTap;
  final Widget? trailing;

  const ModeRow({
    super.key,
    required this.title,
    required this.detail,
    required this.selected,
    required this.busy,
    required this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
          child: Row(
            children: [
              SizedBox(
                width: 22,
                height: 22,
                child: busy
                    ? const Padding(
                        padding: EdgeInsets.all(2),
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.ink,
                        ),
                      )
                    : RadioMark(selected: selected),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontFamily: AppFonts.text,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detail,
                      style: const TextStyle(
                        fontFamily: AppFonts.text,
                        fontSize: 13,
                        color: AppColors.inkSubtle,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 4),
                trailing!,
              ] else
                const SizedBox(width: 8),
            ],
          ),
        ),
      ),
    );
  }
}

/// A radio-style mark: a filled center when selected.
class RadioMark extends StatelessWidget {
  final bool selected;

  const RadioMark({super.key, required this.selected});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? AppColors.ink : AppColors.grey300,
          width: selected ? 6 : 1.5,
        ),
      ),
    );
  }
}
