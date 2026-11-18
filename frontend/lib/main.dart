import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'core/api/api_client.dart';
import 'core/api/providers.dart';
import 'core/constants/api_constants.dart';
import 'core/location/location_service.dart';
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

  // Best-effort: push GPS + timezone to the backend so the current-prayer
  // redirect works. Silent on failure (retries on next launch).
  await _syncLocationIfNeeded(apiClient);

  runApp(
    ProviderScope(
      overrides: [secureStorageProvider.overrideWithValue(secureStorage)],
      child: App(secureStorage: secureStorage),
    ),
  );
}

Future<void> _syncLocationIfNeeded(ApiClient apiClient) async {
  try {
    if (!await apiClient.secureStorage.hasAccessToken()) return;
    final location = await LocationService().getLocation();
    if (location == null) return;
    await apiClient.dio.put(
      ApiConstants.userLocation,
      data: {
        'latitude': location.latitude,
        'longitude': location.longitude,
        'timezone': location.timezone,
      },
    );
  } catch (_) {
    // Non-blocking: location sync is best-effort.
  }
}
