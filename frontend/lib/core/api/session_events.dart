import 'package:flutter/foundation.dart';

/// Emits whenever the stored session can no longer be refreshed.
final ValueNotifier<int> sessionExpiredNotifier = ValueNotifier<int>(0);

void notifySessionExpired() {
  sessionExpiredNotifier.value++;
}
