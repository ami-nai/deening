import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/error/failures.dart';
import '../../../../shared/theme/prayer_screen_theme.dart';
import '../../domain/entities/prayer_log_entity.dart';
import '../../domain/entities/prayer_status_entity.dart';
import '../providers/prayer_provider.dart';
import 'kaza_choice_sheet.dart';

String _label(String prayer) =>
    PrayerScreenTheme.byPrayer[prayer]?.label ?? prayer;

/// The message for a failed mark: the backend's reason when it refused the
/// prayer (e.g. its time hasn't started), else a generic retry.
String markFailureMessage(Object error) => error is ValidationFailure
    ? error.message
    : 'Could not mark this prayer. Try again.';

/// Logs [prayer] for its backend-resolved prayer date, then returns home with
/// an Undo snackbar. A prayer earlier than the current one first asks whether
/// it was prayed on time or as kaza. [onMarked] runs after a successful log,
/// with the stored choice, and before leaving, so the screen can show its
/// confirmation. A prayer already marked (e.g. on another device) keeps its
/// mark and gets no Undo. Shows a SnackBar on failure.
Future<void> markPrayer(
  BuildContext context,
  WidgetRef ref,
  String prayer, {
  Future<void> Function(bool kaza)? onMarked,
}) async {
  final String date;
  final PrayerLogEntity log;
  try {
    // Always get the backend's current date; cached/device dates can be wrong
    // after midnight, app suspension, or a timezone change.
    final status = await ref.refresh(prayerStatusProvider.future);
    if (!context.mounted) return;
    date = status.dateFor(prayer);
    final bool kaza;
    switch (status.ruleFor(date, prayer)) {
      case MarkRule.notYet:
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text("${_label(prayer)}'s time hasn't started yet."),
        ));
        return;
      case MarkRule.tooOld:
        return;
      case MarkRule.onTime:
        kaza = false;
      case MarkRule.choose:
        final choice = await askKaza(context, _label(prayer));
        if (choice == null || !context.mounted) return;
        kaza = choice;
    }
    log = await ref
        .read(prayerNotifierProvider.notifier)
        .logPrayer(date: date, prayer: prayer, kaza: kaza);
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(markFailureMessage(error))),
      );
    }
    return;
  }

  HapticFeedback.mediumImpact();
  await onMarked?.call(log.kaza);
  if (!context.mounted) return;

  // Captured before leaving: this screen's ref is gone once home is shown,
  // but the Undo action still needs to reach the providers.
  final container = ProviderScope.containerOf(context, listen: false);
  final messenger = ScaffoldMessenger.of(context);
  context.go('/home');
  final how = log.kaza ? 'as kaza' : 'as prayed';
  if (!log.created) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('${_label(prayer)} was already marked $how'),
        duration: const Duration(seconds: 5),
        persist: false,
      ));
    return;
  }
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text('${_label(prayer)} marked $how'),
      duration: const Duration(seconds: 5),
      persist: false,
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () async {
          try {
            await container
                .read(prayerNotifierProvider.notifier)
                .unlogPrayer(date: date, prayer: prayer);
          } catch (_) {
            messenger.showSnackBar(const SnackBar(
              content: Text('Could not undo. Open the prayer to unmark it.'),
            ));
          }
        },
      ),
    ));
}

/// Removes the mark for [prayer] on its backend-resolved prayer date and stays
/// on the current screen. Returns whether it succeeded.
Future<bool> unmarkPrayer(
  BuildContext context,
  WidgetRef ref,
  String prayer,
) async {
  try {
    final status = await ref.refresh(prayerStatusProvider.future);
    await ref
        .read(prayerNotifierProvider.notifier)
        .unlogPrayer(date: status.dateFor(prayer), prayer: prayer);
    return true;
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Could not unmark this prayer. Try again.')),
      );
    }
    return false;
  }
}
