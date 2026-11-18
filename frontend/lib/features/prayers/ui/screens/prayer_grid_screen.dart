import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/prayer_provider.dart';

class PrayerGridScreen extends ConsumerWidget {
  const PrayerGridScreen({super.key});

  String _today() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}'
        '-${now.day.toString().padLeft(2, '0')}';
  }

  String _shiftMonth(String month, int delta) {
    final parts = month.split('-');
    var year = int.parse(parts[0]);
    var monthNumber = int.parse(parts[1]) + delta;
    if (monthNumber == 0) {
      monthNumber = 12;
      year -= 1;
    } else if (monthNumber == 13) {
      monthNumber = 1;
      year += 1;
    }
    return '$year-${monthNumber.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = ref.watch(selectedMonthProvider);
    final state = ref.watch(prayerNotifierProvider);
    final today = _today();

    return Scaffold(
      appBar: AppBar(
        title: Text('Prayers $month'),
        actions: [
          IconButton(
            icon: const Icon(Icons.chevron_left),
            tooltip: 'Previous month',
            onPressed: () => ref.read(selectedMonthProvider.notifier).state =
                _shiftMonth(month, -1),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            tooltip: 'Next month',
            onPressed: () => ref.read(selectedMonthProvider.notifier).state =
                _shiftMonth(month, 1),
          ),
        ],
      ),
      body: state.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              '$error',
              textAlign: TextAlign.center,
            ),
          ),
        ),
        data: (days) => Column(
          children: [
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.all(12),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                ),
                itemCount: days.length,
                itemBuilder: (context, index) {
                  final day = days[index];
                  final dayNumber = day.date.split('-').last;
                  return Card(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          dayNumber,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${day.count}',
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ElevatedButton(
                    onPressed: () => ref
                        .read(prayerNotifierProvider.notifier)
                        .logPrayer(date: today, prayer: 'fazr'),
                    child: const Text('Log Fazr today'),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton(
                    onPressed: () => ref
                        .read(prayerNotifierProvider.notifier)
                        .unlogPrayer(date: today, prayer: 'fazr'),
                    child: const Text('Unlog Fazr'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}