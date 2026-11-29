import 'package:equatable/equatable.dart';

/// Frontière géolocalisation — aucun plugin, aucun Flutter/Dio ici.
/// Les widgets reçoivent cette interface : les tests fournissent un faux
/// déterministe et restent hors ligne (jamais de plugin natif).
enum LocationAccess { granted, denied, deniedForever, disabled, unavailable }

/// Coordonnées utiles au domaine livraison, sans dépendance à `geolocator`.
final class GeoCoordinates extends Equatable {
  const GeoCoordinates({required this.lat, required this.lng});

  final double lat;
  final double lng;

  @override
  List<Object?> get props => [lat, lng];

  @override
  String toString() => 'GeoCoordinates($lat, $lng)';
}

abstract interface class LocationService {
  /// GPS système activé (indépendant de la permission applicative).
  Future<bool> isEnabled();

  Future<LocationAccess> checkPermission();

  /// Demande la permission à l'utilisateur si elle est encore indéterminée.
  Future<LocationAccess> requestPermission();

  /// Position réelle, ou une exception en cas d'échec du fournisseur.
  Future<GeoCoordinates> currentPosition();
}
