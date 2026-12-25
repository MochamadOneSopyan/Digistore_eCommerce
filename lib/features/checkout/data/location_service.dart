import 'dart:ui';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

final locationServiceProvider = Provider<LocationService>((ref) {
  return LocationService();
});

class LocationResult {
  final double latitude;
  final double longitude;
  final String formattedAddress;

  const LocationResult({
    required this.latitude,
    required this.longitude,
    required this.formattedAddress,
  });
}

class LocationService {
  final Geocoding _geocoding = Geocoding(locale: const Locale('id', 'ID'));

  /// Memeriksa layanan GPS dan izin lokasi, lalu mengambil posisi saat ini.
  Future<Position> getCurrentPosition() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw 'Layanan lokasi (GPS) tidak aktif. Mohon aktifkan GPS Anda.';
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        throw 'Izin akses lokasi ditolak.';
      }
    }

    if (permission == LocationPermission.deniedForever) {
      throw 'Izin lokasi ditolak permanen. Aktifkan melalui Pengaturan aplikasi.';
    }

    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );
    } catch (_) {
      final lastKnown = await Geolocator.getLastKnownPosition();
      if (lastKnown != null) return lastKnown;
      throw 'Gagal mendapatkan posisi GPS saat ini. Pastikan sinyal GPS aktif.';
    }
  }

  /// Mengubah koordinat (latitude, longitude) menjadi alamat yang mudah dibaca.
  Future<String> reverseGeocode(double latitude, double longitude) async {
    try {
      final placemarks = await _geocoding.placemarkFromCoordinates(latitude, longitude);
      if (placemarks.isEmpty) {
        return _formatFallbackCoords(latitude, longitude);
      }

      final place = placemarks.first;
      final parts = <String>[
        if ((place.street ?? '').trim().isNotEmpty) place.street!.trim(),
        if ((place.subLocality ?? '').trim().isNotEmpty) place.subLocality!.trim(),
        if ((place.locality ?? '').trim().isNotEmpty) place.locality!.trim(),
        if ((place.subAdministrativeArea ?? '').trim().isNotEmpty)
          place.subAdministrativeArea!.trim(),
        if ((place.administrativeArea ?? '').trim().isNotEmpty)
          place.administrativeArea!.trim(),
        if ((place.postalCode ?? '').trim().isNotEmpty) place.postalCode!.trim(),
      ];

      final uniqueParts = <String>[];
      for (final part in parts) {
        if (!uniqueParts.contains(part)) {
          uniqueParts.add(part);
        }
      }

      if (uniqueParts.isEmpty) {
        return _formatFallbackCoords(latitude, longitude);
      }
      return uniqueParts.join(', ');
    } catch (_) {
      return _formatFallbackCoords(latitude, longitude);
    }
  }

  /// Mencari koordinat dari kata kunci alamat.
  Future<Location?> searchAddress(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return null;

    try {
      final locations = await _geocoding.locationFromAddress(trimmed);
      if (locations.isEmpty) return null;
      return locations.first;
    } catch (_) {
      return null;
    }
  }

  String _formatFallbackCoords(double latitude, double longitude) {
    return 'Koordinat (${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)})';
  }
}
