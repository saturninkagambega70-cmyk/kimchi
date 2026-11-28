import '../domain/delivery.dart';

/// Carte Kimchi — couche d'abstraction minimale (s04 raffinement) : OSM via
/// `flutter_map` aujourd'hui, provider Google Maps branchable en prod.
/// Seule la bbox Ouaga + le test pur vivent ici ; les widgets carte restent
/// les seuls à dépendre de `flutter_map` (jamais le domaine ni le gate).

/// Bbox Ouaga — source unique (ex-`MapPinControl.bounds`).
const ouagaBounds = (
  minLat: 12.25,
  maxLat: 12.45,
  minLng: -1.62,
  maxLng: -1.42,
);

/// Pré-filtre UX : le centre de la carte est-il dans la zone couverte ?
/// Le gate serveur (`confirmDeliveryLocation`, distance → fee BR-01) reste
/// la seule vérité au checkout.
bool inOuaga(ZonePoint p) {
  final b = ouagaBounds;
  return p.lat >= b.minLat &&
      p.lat <= b.maxLat &&
      p.lng >= b.minLng &&
      p.lng <= b.maxLng;
}

/// Vue carte commune — aujourd'hui : OSM + `flutter_map` (cf. `TileConfig`) ;
/// demain : `google_map_provider.dart` (stub prod, non codé à ce stade).
abstract interface class KimchiMapView {
  /// Centre initial de la caméra.
  ZonePoint get initialCenter;

  /// Zoom initial conseillé.
  double get initialZoom;
}
