import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/data/catalog.dart';
import '../../../../core/domain/delivery.dart';
import '../../../../core/models/models.dart'
    show RestaurantModel, MultiRestaurantCheckoutSummary;
import '../../../../core/models/models.dart' as legacy show CartLine;
import '../../../cart/domain/entities/cart_line.dart' as cart;

/// checkpoints honnêtes : ce Cubit ne simule aucune commande ni GPS. Il ne
/// calcule que le repère choisi par l'utilisateur et le gate de livraison
/// (distance réelle calculée depuis les zones du catalogue).
final class DeliveryState extends Equatable {
  const DeliveryState({
    this.pin,
    this.landmark,
    this.decisions = const <String, DeliveryDecision>{},
    this.fees = const <String, int>{},
    this.distances = const <String, double>{},
    this.fulfillments = const <String, FulfillmentMode>{},
    this.contactPhone,
    this.phoneVerified = false,
    this.verifiedUserId,
    this.specialInstructions,
    this.promoCode,
  });

  final ZonePoint? pin;
  final String? landmark;
  final Map<String, DeliveryDecision> decisions;
  final Map<String, int> fees;
  final Map<String, double> distances;
  final Map<String, FulfillmentMode> fulfillments;
  final String? contactPhone;

  /// Preuve locale d'OTP, toujours rattachée à une identité : `null` = invité.
  /// Elle ne survit ni à un logout, ni à une 401, ni à un changement de compte.
  final bool phoneVerified;
  final String? verifiedUserId;

  final String? specialInstructions;
  final String? promoCode;

  /// Un numéro vérifié pour un autre compte ne doit jamais être réutilisé.
  bool phoneVerifiedFor(String? userId) =>
      phoneVerified && verifiedUserId == userId;

  FulfillmentMode fulfillmentOf(String restaurantId) =>
      fulfillments[restaurantId] ?? FulfillmentMode.delivery;

  /// Adresse texte saisie par l'utilisateur — suffisante pour livrer. Le pin
  /// carte reste un repère optionnel (l'API n'attend ni lat ni lng).
  bool get hasDeliveryAddress =>
      landmark != null && landmark!.trim().isNotEmpty;

  /// Ids des groupes livrés (ceux qui ont besoin d'une adresse, pas d'un pin).
  List<String> restaurantIdsNeedingAddress(Iterable<String> restaurantIds) =>
      restaurantIds
          .where((id) => fulfillmentOf(id) == FulfillmentMode.delivery)
          .toList(growable: false);

  /// Conservé pour les écrans historiques : la livraison ne dépend plus du pin.
  List<String> restaurantIdsNeedingPin(Iterable<String> restaurantIds) =>
      restaurantIdsNeedingAddress(restaurantIds);

  /// Frais affichés : palier calculé au centre de zone quand aucun pin n'a
  /// été posé, ou distance réelle au repère confirmé. Jamais de faux GPS.
  int feeFor(String restaurantId) =>
      fulfillmentOf(restaurantId) == FulfillmentMode.pickup
      ? 0
      : (fees[restaurantId] ?? 0);

  @override
  List<Object?> get props => [
    pin,
    landmark,
    decisions,
    fees,
    distances,
    fulfillments,
    contactPhone,
    phoneVerified,
    verifiedUserId,
    specialInstructions,
    promoCode,
  ];
}

enum FulfillmentMode { delivery, pickup }

/// Remplace l'ancien `AppState` gate livraison / champs du tunnel de
/// confirmation. Les données restent en mémoire : aucun faux GPS persisté.
class DeliveryCubit extends Cubit<DeliveryState> {
  DeliveryCubit({Iterable<RestaurantModel>? restaurants})
    : _restaurants = List<RestaurantModel>.unmodifiable(
        restaurants ?? Catalog.restaurants,
      ),
      super(const DeliveryState());

  /// Catalogue de référence du gate. Les IDs API sont des ObjectId : le
  /// catalogue legacy seul ne suffit pas à valider le tunnel de confirmation.
  List<RestaurantModel> _restaurants;

  /// Adopte les restaurants de la zone active (déjà convertis en modèles UI
  /// avec les zones de l'onboarding). Sans pin, les frais sont recalculés
  /// depuis cette zone ; aucun géocodage n'est inventé.
  void setActiveRestaurants(Iterable<RestaurantModel> restaurants) {
    final next = List<RestaurantModel>.unmodifiable(restaurants);
    _restaurants = next.isEmpty ? Catalog.restaurants : next;
    if (state.pin == null && state.hasDeliveryAddress) {
      setAddress(
        state.landmark,
        restaurantIds: <String>{...state.fees.keys, ...state.decisions.keys},
      );
    }
  }

  RestaurantModel? _restaurant(String id) {
    for (final restaurant in _restaurants) {
      if (restaurant.id == id) return restaurant;
    }
    return Catalog.restaurantById(id);
  }

  /// Frais affichés sans pin : palier réel de la zone active quand l'API le
  /// fournit, sinon palier de base du prototype.
  int _baseFeeOf(RestaurantModel restaurant) =>
      restaurant.deliveryFeeXof ?? deliveryFee(0) ?? 1000;

  /// Un groupe est valide si le minimum est atteint et si le mode choisi est
  /// réellement desservi : adresse texte renseignée pour la livraison (le pin
  /// est optionnel), ou retrait autorisé. Un pin posé hors zone reste bloqué.
  bool groupValid(String restaurantId, {required int subtotalXof}) {
    final restaurant = _restaurant(restaurantId);
    if (restaurant == null) return false;
    if (subtotalXof < restaurant.minOrderXof) return false;
    if (state.fulfillmentOf(restaurantId) == FulfillmentMode.pickup) {
      return restaurant.pickupEnabled;
    }
    if (!state.hasDeliveryAddress) return false;
    final decision = state.decisions[restaurantId];
    return decision == null || decision is DeliveryDeliverable;
  }

  bool deliveryGateSatisfied(Iterable<cart.CartLine> lines) {
    final ids = <String>[];
    for (final line in lines) {
      if (!ids.contains(line.restaurantId)) ids.add(line.restaurantId);
    }
    return ids.isNotEmpty &&
        ids.every(
          (id) => groupValid(
            id,
            subtotalXof: lines
                .where((line) => line.restaurantId == id)
                .fold(0, (sum, line) => sum + line.totalXof),
          ),
        );
  }

  void setFulfillment(String restaurantId, FulfillmentMode? mode) {
    final next = Map<String, FulfillmentMode>.of(state.fulfillments);
    if (mode == null) {
      next.remove(restaurantId);
    } else {
      next[restaurantId] = mode;
    }
    emit(state.copyWith(fulfillments: next));
  }

  /// Enregistre l'adresse texte. Sans pin, on applique le palier de base de la
  /// zone choisie à l'onboarding : le frais affiché reste réel et honnête,
  /// aucune coordonnée n'est inventée ni envoyée à l'API.
  void setAddress(
    String? address, {
    Iterable<String> restaurantIds = const <String>[],
  }) {
    final trimmed = address?.trim();
    final hasPin = state.pin != null;
    final decisions = <String, DeliveryDecision>{};
    final fees = <String, int>{};
    if (!hasPin) {
      for (final id in restaurantIds) {
        if (state.fulfillmentOf(id) == FulfillmentMode.pickup) continue;
        final restaurant = _restaurant(id);
        if (restaurant == null) continue;
        final fee = _baseFeeOf(restaurant);
        decisions[id] = DeliveryDeliverable(feeXof: fee, distanceKm: 0);
        fees[id] = fee;
      }
    }
    emit(
      state.copyWith(
        landmark: trimmed == null || trimmed.isEmpty ? null : trimmed,
        clearLandmark: trimmed == null || trimmed.isEmpty,
        decisions: hasPin ? state.decisions : decisions,
        fees: hasPin ? state.fees : fees,
      ),
    );
  }

  Map<String, DeliveryDecision> confirmDeliveryLocation({
    required double lat,
    required double lng,
    String? landmark,
    required Iterable<String> restaurantIds,
  }) {
    final pin = ZonePoint(lat: lat, lng: lng);
    final trimmed = landmark?.trim();
    final decisions = <String, DeliveryDecision>{};
    final fees = <String, int>{};
    final distances = <String, double>{};

    for (final id in restaurantIds) {
      final restaurant = _restaurant(id);
      if (restaurant == null) continue;
      final center = ZonePoint(
        lat: restaurant.zoneCenterLat,
        lng: restaurant.zoneCenterLng,
      );
      final km = haversineKm(center, pin);
      final decision = deliveryDecision(
        km: km,
        inZone: km <= restaurant.zoneRadiusKm,
        pickupEnabled: restaurant.pickupEnabled,
      );
      decisions[id] = decision;
      if (decision is DeliveryDeliverable) {
        fees[id] = decision.feeXof;
        distances[id] = decision.distanceKm;
      }
    }
    emit(
      DeliveryState(
        pin: pin,
        landmark: trimmed == null || trimmed.isEmpty ? null : trimmed,
        decisions: decisions,
        fees: fees,
        distances: distances,
        fulfillments: state.fulfillments,
        contactPhone: state.contactPhone,
        phoneVerified: state.phoneVerified,
        verifiedUserId: state.verifiedUserId,
        specialInstructions: state.specialInstructions,
        promoCode: state.promoCode,
      ),
    );
    return Map.unmodifiable(decisions);
  }

  void clearDeliveryGate() => emit(
    DeliveryState(
      fulfillments: const <String, FulfillmentMode>{},
      contactPhone: state.contactPhone,
      phoneVerified: state.phoneVerified,
      verifiedUserId: state.verifiedUserId,
      specialInstructions: state.specialInstructions,
      promoCode: state.promoCode,
    ),
  );

  void clear() => emit(const DeliveryState());

  /// Le contact saisi reste, mais sa preuve d'OTP est invalidée : on ne peut
  /// pas prétendre qu'un nouveau compte a validé le numéro d'un précédent.
  void clearPhoneVerification() => emit(
    state.copyWith(
      clearContactPhone: true,
      clearPhoneVerified: true,
      clearVerifiedUserId: true,
    ),
  );

  /// [verifiedUserId] est l'id du compte connecté, ou `null` pour un invité.
  /// Changer de numéro annule la vérification ; ressaisir le même numéro
  /// (ex. tunnel de confirmation) la conserve.
  void setContactPhone(
    String? phone, {
    bool verified = false,
    String? verifiedUserId,
  }) {
    final trimmed = phone?.trim();
    final normalized = trimmed == null || trimmed.isEmpty ? null : trimmed;
    final samePhone = normalized == state.contactPhone && normalized != null;
    emit(
      state.copyWith(
        contactPhone: normalized,
        phoneVerified: verified ? true : (samePhone && state.phoneVerified),
        verifiedUserId: verified
            ? verifiedUserId
            : (samePhone ? state.verifiedUserId : null),
        clearVerifiedUserId: !verified && !samePhone,
      ),
    );
  }

  void setSpecialInstructions(String? value) {
    final trimmed = value?.trim();
    emit(
      state.copyWith(
        specialInstructions: trimmed == null || trimmed.isEmpty
            ? null
            : trimmed,
      ),
    );
  }

  void setPromoCode(String? value) {
    final trimmed = value?.trim().toUpperCase();
    emit(
      state.copyWith(
        promoCode: trimmed == null || trimmed.isEmpty ? null : trimmed,
      ),
    );
  }

  /// Récapitulatif modèle par restaurant pour le tunnel historique (XOF entiers).
  MultiRestaurantCheckoutSummary checkoutSummaryFor(List<cart.CartLine> lines) {
    final ids = <String>[];
    for (final line in lines) {
      if (!ids.contains(line.restaurantId)) ids.add(line.restaurantId);
    }
    final groups = <(RestaurantModel, List<legacy.CartLine>, int, int, int)>[];
    for (final id in ids) {
      final restaurant = _restaurant(id);
      if (restaurant == null) continue;
      final groupLines = [
        for (final line in lines.where((line) => line.restaurantId == id))
          legacy.CartLine(
            itemId: line.itemId,
            restaurantId: line.restaurantId,
            name: line.name,
            priceXof: line.priceXof,
            quantity: line.quantity,
            photoAsset: line.photo,
            note: line.note,
          ),
      ];
      groups.add((
        restaurant,
        groupLines,
        groupLines.fold(0, (sum, line) => sum + line.totalXof),
        state.feeFor(id),
        restaurant.minOrderXof,
      ));
    }
    return MultiRestaurantCheckoutSummary(
      groups: groups
          .map(
            (g) => (
              restaurant: g.$1,
              lines: g.$2,
              subtotalXof: g.$3,
              feeXof: g.$4,
              minOrderXof: g.$5,
            ),
          )
          .toList(growable: false),
      totalItemsCount: lines.fold(0, (sum, line) => sum + line.quantity),
      totalFoodXof: lines.fold(0, (sum, line) => sum + line.totalXof),
      totalDeliveryFeeXof: groups.fold(0, (sum, g) => sum + g.$4),
    );
  }
}

extension on DeliveryState {
  DeliveryState copyWith({
    ZonePoint? pin,
    String? landmark,
    Map<String, DeliveryDecision>? decisions,
    Map<String, int>? fees,
    Map<String, double>? distances,
    Map<String, FulfillmentMode>? fulfillments,
    String? contactPhone,
    bool? phoneVerified,
    String? verifiedUserId,
    String? specialInstructions,
    String? promoCode,
    bool clearPin = false,
    bool clearLandmark = false,
    bool clearContactPhone = false,
    bool clearPhoneVerified = false,
    bool clearVerifiedUserId = false,
    bool clearSpecialInstructions = false,
    bool clearPromoCode = false,
  }) => DeliveryState(
    pin: clearPin ? null : (pin ?? this.pin),
    landmark: clearLandmark ? null : (landmark ?? this.landmark),
    decisions: decisions ?? this.decisions,
    fees: fees ?? this.fees,
    distances: distances ?? this.distances,
    fulfillments: fulfillments ?? this.fulfillments,
    contactPhone: clearContactPhone
        ? null
        : (contactPhone ?? this.contactPhone),
    phoneVerified: clearPhoneVerified
        ? false
        : (phoneVerified ?? this.phoneVerified),
    verifiedUserId: clearVerifiedUserId
        ? null
        : (verifiedUserId ?? this.verifiedUserId),
    specialInstructions: clearSpecialInstructions
        ? null
        : (specialInstructions ?? this.specialInstructions),
    promoCode: clearPromoCode ? null : (promoCode ?? this.promoCode),
  );
}
