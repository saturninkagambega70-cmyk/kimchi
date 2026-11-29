import 'package:geolocator/geolocator.dart';

import 'location_service.dart';

/// Unique adaptateur `geolocator` : tout le code natif est confiné ici.
/// Les erreurs sont laissées à la charge de l'appelant (SnackBar explicite),
/// jamais transformées en crash d'écran.
class GeolocatorLocationService implements LocationService {
  const GeolocatorLocationService({
    this.settings = const LocationSettings(accuracy: LocationAccuracy.high),
  });

  final LocationSettings settings;

  @override
  Future<bool> isEnabled() => Geolocator.isLocationServiceEnabled();

  @override
  Future<LocationAccess> checkPermission() async =>
      _mapPermission(await Geolocator.checkPermission());

  @override
  Future<LocationAccess> requestPermission() async =>
      _mapPermission(await Geolocator.requestPermission());

  @override
  Future<GeoCoordinates> currentPosition() async {
    final position = await Geolocator.getCurrentPosition(
      locationSettings: settings,
    );
    return GeoCoordinates(lat: position.latitude, lng: position.longitude);
  }

  static LocationAccess _mapPermission(LocationPermission permission) =>
      switch (permission) {
        LocationPermission.denied => LocationAccess.denied,
        LocationPermission.deniedForever => LocationAccess.deniedForever,
        LocationPermission.whileInUse ||
        LocationPermission.always => LocationAccess.granted,
        LocationPermission.unableToDetermine => LocationAccess.unavailable,
      };
}
