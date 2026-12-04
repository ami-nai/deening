import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../providers/prayer_provider.dart';

/// Logs [prayer] for its backend-resolved prayer date, then returns home.
/// Shows a SnackBar on failure.
Future<void> markPrayer(
  BuildContext context,
  WidgetRef ref,
  String prayer,
) async {
  try {
    // Always get the backend's current date; cached/device dates can be wrong
    // after midnight, app suspension, or a timezone change.
    final status = await ref.refresh(prayerStatusProvider.future);
    if (!context.mounted) return;
    final date = status.dateFor(prayer);
    await ref
        .read(prayerNotifierProvider.notifier)
        .logPrayer(date: date, prayer: prayer);
    if (context.mounted) context.go('/home');
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not mark this prayer. Try again.')),
      );
    }
  }
}
