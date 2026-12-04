import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:geolocator/geolocator.dart';

class LocationData {
  final double latitude;
  final double longitude;
  final String timezone;

  const LocationData({
    required this.latitude,
    required this.longitude,
    required this.timezone,
  });
}

/// Best-effort GPS + IANA timezone capture. Returns null if permission denied.
class LocationService {
  Future<String> getTimezone() async =>
      (await FlutterTimezone.getLocalTimezone()).identifier;

  Future<LocationData?> getLocation({bool requestPermission = false}) async {
    if (!await Geolocator.isLocationServiceEnabled()) return null;
    final permission = await _ensurePermission(requestPermission);
    if (permission == null) return null;

    final position = await Geolocator.getCurrentPosition(
      locationSettings:
          const LocationSettings(timeLimit: Duration(seconds: 15)),
    );
    final timezone = await getTimezone();

    return LocationData(
      latitude: position.latitude,
      longitude: position.longitude,
      timezone: timezone,
    );
  }

  Future<LocationPermission?> _ensurePermission(bool request) async {
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied && request) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return null;
    }
    return permission;
  }
}
