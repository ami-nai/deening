import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/app.dart';
import 'package:frontend/core/api/providers.dart';
import 'package:frontend/core/location/location_sync.dart';
import 'package:frontend/core/storage/secure_storage.dart';
import 'logout_test.dart' show MemorySecureStorage;

void main() {
  testWidgets('App renders sign in after splash without a session',
      (tester) async {
    final storage = SecureStorage(storage: MemorySecureStorage());
    await tester.pumpWidget(ProviderScope(overrides: [
      secureStorageProvider.overrideWithValue(storage),
      locationSyncProvider.overrideWithValue(() async => false),
    ], child: App(secureStorage: storage)));
    await tester.pumpAndSettle();
    expect(find.text('Sign in'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
