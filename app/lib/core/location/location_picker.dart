import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';

import '../i18n/i18n.dart';
import 'geolocator_location_service.dart';
import 'location_service.dart';

/// Composition root léger pour la géolocalisation : le service injecté dans
/// get_it est utilisé en prod, l'adaptateur réel en secours pour les écrans
/// isolés. Les tests passent leur propre faux directement au widget.
LocationService defaultLocationService() =>
    GetIt.instance.isRegistered<LocationService>()
    ? GetIt.instance<LocationService>()
    : const GeolocatorLocationService();

/// Parcours GPS partagé (carte plein écran + aperçu du tunnel) : permission,
/// service système, position, et erreurs traduites en SnackBar quand
/// [notifyOnFailure] est vrai (défaut). Les tentatives automatiques à
/// l'ouverture d'un écran passent `notifyOnFailure: false` : l'utilisateur
/// n'a pas demandé cette lecture, on échoue donc silencieusement.
/// Ne lance jamais d'exception vers l'UI.
Future<GeoCoordinates?> pickCurrentLocation(
  BuildContext context, {
  LocationService? service,
  bool notifyOnFailure = true,
}) async {
  // Capturé avant le premier await : aucun BuildContext n'est traversé
  // après une attente asynchrone (règle use_build_context_synchronously).
  final messenger = notifyOnFailure ? ScaffoldMessenger.maybeOf(context) : null;
  final source = service ?? defaultLocationService();
  try {
    if (!await source.isEnabled()) {
      _snack(messenger, t('client.location.gpsDisabled'));
      return null;
    }
    var access = await source.checkPermission();
    if (access == LocationAccess.denied) {
      access = await source.requestPermission();
    }
    switch (access) {
      case LocationAccess.granted:
        break;
      case LocationAccess.denied:
      case LocationAccess.deniedForever:
        _snack(messenger, t('client.location.gpsDenied'));
        return null;
      case LocationAccess.disabled:
        _snack(messenger, t('client.location.gpsDisabled'));
        return null;
      case LocationAccess.unavailable:
        _snack(messenger, t('client.location.gpsUnavailable'));
        return null;
    }
    return await source.currentPosition();
  } on Object {
    // Plugin absent, position introuvable, délai dépassé : on reste sur l'écran
    // courant avec un message clair, jamais un crash.
    _snack(messenger, t('client.location.gpsUnavailable'));
    return null;
  }
}

void _snack(ScaffoldMessengerState? messenger, String message) {
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
