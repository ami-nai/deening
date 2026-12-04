import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'core/api/api_client.dart';
import 'core/api/providers.dart';
import 'core/storage/secure_storage.dart';
import 'app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load .env BEFORE anything reads ApiConstants (it throws if not loaded).
  await dotenv.load();

  // Initialize secure storage
  final secureStorage = SecureStorage();

  // Initialize API client
  final apiClient = ApiClient();
  await apiClient.init(secureStorage: secureStorage);

  runApp(
    ProviderScope(
      overrides: [secureStorageProvider.overrideWithValue(secureStorage)],
      child: App(secureStorage: secureStorage),
    ),
  );
}
