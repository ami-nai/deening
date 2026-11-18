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
  Future<LocationData?> getLocation() async {
    final permission = await _ensurePermission();
    if (permission == null) return null;

    final position = await Geolocator.getCurrentPosition();
    final tzInfo = await FlutterTimezone.getLocalTimezone();

    return LocationData(
      latitude: position.latitude,
      longitude: position.longitude,
      timezone: tzInfo.identifier,
    );
  }

  Future<LocationPermission?> _ensurePermission() async {
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return null;
    }
    return permission;
  }
}