import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../providers/prayer_provider.dart';

/// Logs [prayer] for today (backend timezone date), then pops back home.
/// Shows a SnackBar on failure.
Future<void> markPrayer(
  BuildContext context,
  WidgetRef ref,
  String prayer,
) async {
  final notifier = ref.read(prayerNotifierProvider.notifier);
  final status = ref.read(prayerStatusProvider).value;
  final date = status?.date ?? _localToday();

  try {
    await notifier.logPrayer(date: date, prayer: prayer);
    if (context.mounted) context.pop();
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not mark this prayer. Try again.')),
      );
    }
  }
}

String _localToday() {
  final now = DateTime.now();
  return '${now.year}-${now.month.toString().padLeft(2, '0')}'
      '-${now.day.toString().padLeft(2, '0')}';
}