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
  final String? specialInstructions;
  final String? promoCode;

  FulfillmentMode fulfillmentOf(String restaurantId) =>
      fulfillments[restaurantId] ?? FulfillmentMode.delivery;

  /// Ids des groupes livrés (ceux qui ont besoin d'un pin confirmé).
  List<String> restaurantIdsNeedingPin(Iterable<String> restaurantIds) =>
      restaurantIds
          .where((id) => fulfillmentOf(id) == FulfillmentMode.delivery)
          .toList(growable: false);

  /// Aucun frais ne peut être affiché avant la confirmation du pin : on ne
  /// facture jamais une distance supposée (FR-08, honnêteté des checkpoints).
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
    specialInstructions,
    promoCode,
  ];
}

enum FulfillmentMode { delivery, pickup }

/// Remplace l'ancien `AppState` gate livraison / champs du tunnel de
/// confirmation. Les données restent en mémoire : aucun faux GPS persisté.
class DeliveryCubit extends Cubit<DeliveryState> {
  DeliveryCubit() : super(const DeliveryState());

  /// Un groupe est valide si le minimum est atteint et si le mode choisi est
  /// réellement desservi (livraison confirmée par le gate ou retrait autorisé).
  bool groupValid(String restaurantId, {required int subtotalXof}) {
    final restaurant = Catalog.restaurantById(restaurantId);
    if (restaurant == null) return false;
    if (subtotalXof < restaurant.minOrderXof) return false;
    if (state.fulfillmentOf(restaurantId) == FulfillmentMode.pickup) {
      return restaurant.pickupEnabled;
    }
    return state.decisions[restaurantId] is DeliveryDeliverable;
  }

  bool deliveryGateSatisfied(Iterable<cart.CartLine> lines) {
    final ids = <String>[];
    for (final line in lines) {
      if (!ids.contains(line.restaurantId)) ids.add(line.restaurantId);
    }
    return state.pin != null &&
        ids.isNotEmpty &&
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
      final restaurant = Catalog.restaurantById(id);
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
      specialInstructions: state.specialInstructions,
      promoCode: state.promoCode,
    ),
  );

  void clear() => emit(const DeliveryState());

  void setContactPhone(String? phone) {
    final trimmed = phone?.trim();
    emit(
      state.copyWith(
        contactPhone: trimmed == null || trimmed.isEmpty ? null : trimmed,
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
      final restaurant = Catalog.restaurantById(id);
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
    String? specialInstructions,
    String? promoCode,
    bool clearPin = false,
    bool clearLandmark = false,
    bool clearContactPhone = false,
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
    specialInstructions: clearSpecialInstructions
        ? null
        : (specialInstructions ?? this.specialInstructions),
    promoCode: clearPromoCode ? null : (promoCode ?? this.promoCode),
  );
}
