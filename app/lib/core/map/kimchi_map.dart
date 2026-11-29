import '../domain/delivery.dart';

/// Carte Kimchi — couche d'abstraction minimale (s04 raffinement) : OSM via
/// `flutter_map` aujourd'hui, provider Google Maps branchable en prod.
/// Seules les bboxes couvertes et les tests purs vivent ici ; les widgets
/// carte restent les seuls à dépendre de `flutter_map` (jamais le domaine).

/// Bbox Ouaga — source unique (ex-`MapPinControl.bounds`).
const ouagaBounds = (
  minLat: 12.25,
  maxLat: 12.45,
  minLng: -1.62,
  maxLng: -1.42,
);

/// Koudougou — centre de la zone (source : seed API `zones`). Le rayon
/// couvert est d'environ 8 km (~0,07° en latitude, ~0,08° en longitude à
/// cette latitude), soit la ville et ses quartiers périphériques.
const koudougouCenter = ZonePoint(lat: 12.2526, lng: -2.3627);

const koudougouBounds = (
  minLat: 12.18,
  maxLat: 12.33,
  minLng: -2.45,
  maxLng: -2.28,
);

const koudougouZoneId = 'koudougou';

bool _inBounds(
  ZonePoint p,
  ({double minLat, double maxLat, double minLng, double maxLng}) b,
) =>
    p.lat >= b.minLat &&
    p.lat <= b.maxLat &&
    p.lng >= b.minLng &&
    p.lng <= b.maxLng;

/// Pré-filtre UX : le repère est-il dans une zone couverte (Ouaga + Koudougou) ?
/// Le gate serveur (distance → fee BR-01) reste la seule vérité au checkout.
bool inCoveredZone(ZonePoint p) =>
    _inBounds(p, ouagaBounds) || _inBounds(p, koudougouBounds);

bool inKoudougou(ZonePoint p) => _inBounds(p, koudougouBounds);

/// Ancien nom conservé pour les appels historiques : la couverture inclut
/// désormais Koudougou. Préférer [inCoveredZone].
@Deprecated('Utiliser inCoveredZone (Ouaga + Koudougou)')
bool inOuaga(ZonePoint p) => inCoveredZone(p);

/// Id de la zone à afficher/sauvegarder pour un repère : Koudougou quand le
/// point y est, sinon la zone active choisie à l'onboarding (Ouaga).
String coveredZoneId(ZonePoint p, String activeZoneId) =>
    inKoudougou(p) ? koudougouZoneId : activeZoneId;

/// Vue carte commune — aujourd'hui : OSM + `flutter_map` (cf. `TileConfig`) ;
/// demain : `google_map_provider.dart` (stub prod, non codé à ce stade).
abstract interface class KimchiMapView {
  /// Centre initial de la caméra.
  ZonePoint get initialCenter;

  /// Zoom initial conseillé.
  double get initialZoom;
}
