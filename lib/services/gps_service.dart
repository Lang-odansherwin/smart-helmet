import 'package:geolocator/geolocator.dart';

class GPSService {
  static final GPSService _instance = GPSService._internal();
  factory GPSService() => _instance;
  GPSService._internal();

  Position? _lastPosition;
  Position? get lastPosition => _lastPosition;

  String get locationString {
    if (_lastPosition == null) return 'Baguio City, PH';
    return '${_lastPosition!.latitude.toStringAsFixed(4)}° N, '
        '${_lastPosition!.longitude.toStringAsFixed(4)}° E';
  }

  String get coordinatesString {
    if (_lastPosition == null) return '16.4023° N, 120.5960° E';
    return '${_lastPosition!.latitude.toStringAsFixed(4)}° N, '
        '${_lastPosition!.longitude.toStringAsFixed(4)}° E';
  }

  // ─── Request permission and get location ─────────────────────────────────
  Future<bool> requestPermission() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return false;

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return false;
    }

    if (permission == LocationPermission.deniedForever) return false;
    return true;
  }

  Future<Position?> getCurrentPosition() async {
    try {
      bool hasPermission = await requestPermission();
      if (!hasPermission) return null;

      _lastPosition = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 10),
      );
      return _lastPosition;
    } catch (e) {
      return null;
    }
  }

  // ─── Build Google Maps URL for sharing ───────────────────────────────────
  String getMapsUrl() {
    if (_lastPosition == null) {
      return 'https://maps.google.com/?q=16.4023,120.5960';
    }
    return 'https://maps.google.com/?q='
        '${_lastPosition!.latitude},${_lastPosition!.longitude}';
  }
}
