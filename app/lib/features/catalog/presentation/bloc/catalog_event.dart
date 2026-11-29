import 'package:equatable/equatable.dart';

sealed class CatalogEvent extends Equatable {
  const CatalogEvent();

  @override
  List<Object?> get props => [];
}

/// Chargement initial : zones + page restaurants + menus de la zone.
final class CatalogStarted extends CatalogEvent {
  const CatalogStarted({required this.zoneId});

  final String zoneId;

  @override
  List<Object?> get props => [zoneId];
}

/// Changement de zone (pilule du header / onboarding) — recharge tout.
final class CatalogZoneSelected extends CatalogEvent {
  const CatalogZoneSelected(this.zoneId);

  final String zoneId;

  @override
  List<Object?> get props => [zoneId];
}

/// Retry explicite (F7) et refresh après retour réseau.
final class CatalogRefreshed extends CatalogEvent {
  const CatalogRefreshed();
}

final class CatalogPageRequested extends CatalogEvent {
  const CatalogPageRequested(this.page);

  final int page;

  @override
  List<Object?> get props => [page];
}
