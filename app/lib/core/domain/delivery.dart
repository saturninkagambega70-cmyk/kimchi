import 'dart:math' as math;

import 'package:intl/intl.dart';

/// Domaine livraison (s04) — portage de `lib/domain/delivery.ts` + haversine.
/// Fonctions pures : distance → paliers de frais (BR-01) et decision de gate.

const deliveryMaxKm = 22.0;
const _earthRadiusKm = 6371.0;

class ZonePoint {
  const ZonePoint({required this.lat, required this.lng});

  final double lat;
  final double lng;
}

/// Distance haversine non arrondie (km) — seule source pour choisir le palier.
double haversineKm(ZonePoint a, ZonePoint b) {
  double toRad(double deg) => deg * math.pi / 180;
  final dLat = toRad(b.lat - a.lat);
  final dLng = toRad(b.lng - a.lng);
  final lat1 = toRad(a.lat);
  final lat2 = toRad(b.lat);
  final h =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(lat1) * math.cos(lat2) * math.sin(dLng / 2) * math.sin(dLng / 2);
  return 2 * _earthRadiusKm * math.asin(math.sqrt(h));
}

/// BR-01 : <9 → 1 000 · 9–14 → 1 500 · 14–18 → 2 000 · 18–22 → 2 500.
int? deliveryFee(double km) {
  if (km < 0 || km.isNaN) return null;
  if (km < 9) return 1000;
  if (km < 14) return 1500;
  if (km < 18) return 2000;
  if (km <= deliveryMaxKm) return 2500;
  return null;
}

sealed class DeliveryDecision {
  const DeliveryDecision();
}

class DeliveryDeliverable extends DeliveryDecision {
  const DeliveryDeliverable({required this.feeXof, required this.distanceKm});

  final int feeXof;
  final double distanceKm;
}

class DeliveryPickupOnly extends DeliveryDecision {
  const DeliveryPickupOnly({required this.distanceKm});

  final double distanceKm;
}

class DeliveryBlocked extends DeliveryDecision {
  const DeliveryBlocked({required this.reason, required this.distanceKm});

  final String reason; // out-of-zone | too-far
  final double distanceKm;
}

/// Gate checkout (AC3) : hors zone d'abord, puis >22 km, sinon palier.
DeliveryDecision deliveryDecision({
  required double km,
  required bool inZone,
  required bool pickupEnabled,
}) {
  if (!inZone) {
    return DeliveryBlocked(reason: 'out-of-zone', distanceKm: km);
  }
  if (km > deliveryMaxKm) {
    return pickupEnabled
        ? DeliveryPickupOnly(distanceKm: km)
        : DeliveryBlocked(reason: 'too-far', distanceKm: km);
  }
  final fee = deliveryFee(km);
  if (fee == null) {
    return pickupEnabled
        ? DeliveryPickupOnly(distanceKm: km)
        : DeliveryBlocked(reason: 'too-far', distanceKm: km);
  }
  return DeliveryDeliverable(feeXof: fee, distanceKm: km);
}

/// Affichage uniquement (« 4,2 km » FR · « 4.2 km » EN) — ne recalcule jamais
/// le palier. Le domaine reste pur Dart : `intl` ne dépend pas de Flutter.
String formatDistanceKm(double km, {String locale = 'fr'}) =>
    '${NumberFormat.decimalPatternDigits(locale: locale, decimalDigits: 1).format(km)} km';
