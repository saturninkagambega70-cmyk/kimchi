import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/catalog.dart';
import '../domain/delivery.dart';
import '../models/models.dart';

/// Etat applicatif du prototype mobile — equivalent memoire des server actions
/// web (`(client)/actions.ts`, cart-provider, account-actions). Invite d'abord
/// (BR-09) : aucune donnee n'exige un compte.
///
/// Les commandes avancent par checkpoints honnetes (FR-08) : le prototype
/// simule la verite serveur avec un timer — jamais de statut affiche avant
/// qu'un checkpoint correspondant existe.
/// Mode de recuperation choisi dans le tunnel de confirmation (Infos).
enum FulfillmentMode { delivery, pickup }

class AppState extends ChangeNotifier {
  AppState() {
    _simTimer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  /// Charge l'etat persistant (cookie `kimchi_onboarded` / zone cote web).
  static Future<AppState> create() async {
    final state = AppState();
    await state._hydrate();
    return state;
  }

  static const _kOnboarded = 'kimchi_onboarded';
  static const _kZoneId = 'kimchi_zone_id';
  static const _kSavedAddresses = 'kimchi_saved_addresses';

  Timer? _simTimer;
  SharedPreferences? _prefs;

  // ── Onboarding / zone / onglets ──────────────────────────────────────────
  bool onboarded = false;
  String zoneId = 'ouaga-2000';
  int shellTab = 0;

  static const tabHome = 0;
  static const tabSearch = 1;
  static const tabOrders = 2;
  static const tabFavorites = 3;
  static const tabAccount = 4;

  Future<void> _hydrate() async {
    _prefs = await SharedPreferences.getInstance();
    onboarded = _prefs?.getBool(_kOnboarded) ?? false;
    zoneId = _prefs?.getString(_kZoneId) ?? 'ouaga-2000';
    savedAddresses.clear();
    final raw = _prefs?.getString(_kSavedAddresses);
    if (raw != null && raw.isNotEmpty) {
      try {
        final list = jsonDecode(raw);
        if (list is List) {
          for (final entry in list) {
            if (entry is Map<String, Object?>) {
              final address = SavedAddress.fromJson(entry);
              if (address != null) savedAddresses.add(address);
            }
          }
        }
      } catch (_) {
        // Seed corrompu : on repart d'une liste vide, jamais de crash.
      }
    }
  }

  void goToTab(int index) {
    if (index == shellTab) return;
    shellTab = index.clamp(0, 4);
    notifyListeners();
  }

  ClientZone get zone => Catalog.zones.firstWhere(
    (z) => z.id == zoneId,
    orElse: () => Catalog.zones.first,
  );

  void selectZone(String id) {
    zoneId = id;
    _prefs?.setString(_kZoneId, id);
    notifyListeners();
  }

  void completeOnboarding() {
    onboarded = true;
    _prefs?.setBool(_kOnboarded, true);
    notifyListeners();
  }

  // ── Compte (facultatif — BR-09) ──────────────────────────────────────────
  String? accountPhone;
  String? accountName;

  bool get isGuest => accountPhone == null;

  void signIn(String phone, {String? name}) {
    accountPhone = phone;
    accountName = name;
    notifyListeners();
  }

  void signOut() {
    accountPhone = null;
    accountName = null;
    notifyListeners();
  }

  void updateAccountName(String name) {
    final cleaned = name.trim();
    if (cleaned.length < 2 || cleaned.length > 50) return;
    accountName = cleaned;
    notifyListeners();
  }

  PaymentMode? get lastPaymentProvider =>
      orders.isEmpty ? null : orders.first.paymentMode;

  // ── Gate livraison multi-restos (s04/s20) : UN pin partagé (même client),
  // UNE fee + UNE décision + UN fulfillment PAR restaurant ───────────────────
  ZonePoint? deliveryPin;
  String? deliveryLandmark;

  /// Fee BR-01 par restaurant (depuis le pin partagé). Absent = non calculé.
  final Map<String, int> deliveryFees = {};

  /// Distance pin→resto par restaurant (affichage uniquement).
  final Map<String, double> deliveryDistances = {};

  /// Décision de gate par restaurant (livrable / retrait-only / bloqué).
  final Map<String, DeliveryDecision> deliveryDecisions = {};

  /// Mode de récupération par restaurant (défaut : livraison).
  final Map<String, FulfillmentMode> fulfillments = {};

  FulfillmentMode fulfillmentOf(String restaurantId) =>
      fulfillments[restaurantId] ?? FulfillmentMode.delivery;

  void setFulfillment(String restaurantId, FulfillmentMode? mode) {
    if (mode == null) {
      fulfillments.remove(restaurantId);
    } else {
      fulfillments[restaurantId] = mode;
    }
    notifyListeners();
  }

  /// Fee effective du groupe : 0 en retrait, fee livrée sinon.
  int feeFor(String restaurantId) =>
      fulfillmentOf(restaurantId) == FulfillmentMode.pickup
      ? 0
      : (deliveryFees[restaurantId] ?? 1000);

  /// Un groupe est valide si : min atteint + (retrait autorisé | livrable).
  bool groupValid(String restaurantId) {
    final restaurant = Catalog.restaurantById(restaurantId);
    if (restaurant == null) return false;
    if (subtotalXofByRestaurant(restaurantId) < restaurant.minOrderXof) {
      return false;
    }
    if (fulfillmentOf(restaurantId) == FulfillmentMode.pickup) {
      return restaurant.pickupEnabled;
    }
    return deliveryDecisions[restaurantId] is DeliveryDeliverable;
  }

  bool get deliveryGateSatisfied =>
      deliveryPin != null &&
      cartRestaurantIds.isNotEmpty &&
      cartRestaurantIds.every(groupValid);

  /// Confirme le pin + repère et (re)calcule fee/décision de CHAQUE groupe
  /// (portage de `confirmDeliveryLocation` en multi-restos).
  Map<String, DeliveryDecision> confirmDeliveryLocation({
    required double lat,
    required double lng,
    String? landmark,
  }) {
    final pin = ZonePoint(lat: lat, lng: lng);
    deliveryPin = pin;
    deliveryLandmark = landmark?.trim().isEmpty == true
        ? null
        : landmark?.trim();
    deliveryDecisions.clear();
    deliveryFees.clear();
    deliveryDistances.clear();
    for (final id in cartRestaurantIds) {
      final restaurant = Catalog.restaurantById(id);
      if (restaurant == null) continue;
      final center = ZonePoint(
        lat: restaurant.zoneCenterLat,
        lng: restaurant.zoneCenterLng,
      );
      final km = haversineKm(center, pin);
      final inZone = km <= restaurant.zoneRadiusKm;
      final decision = deliveryDecision(
        km: km,
        inZone: inZone,
        pickupEnabled: restaurant.pickupEnabled,
      );
      deliveryDecisions[id] = decision;
      if (decision is DeliveryDeliverable) {
        deliveryFees[id] = decision.feeXof;
        deliveryDistances[id] = decision.distanceKm;
      }
    }
    notifyListeners();
    return Map.unmodifiable(deliveryDecisions);
  }

  void clearDeliveryGate() {
    deliveryPin = null;
    deliveryLandmark = null;
    deliveryDistances.clear();
    deliveryFees.clear();
    deliveryDecisions.clear();
  }

  // ── Repères enregistrés (s04, Quartier + Repère — jamais d'adresse
  // postale). Persistés localement, vides au départ (état vide honnête) ─────
  final List<SavedAddress> savedAddresses = [];

  Future<void> _persistAddresses() async {
    await _prefs?.setString(
      _kSavedAddresses,
      jsonEncode(savedAddresses.map((a) => a.toJson()).toList()),
    );
  }

  /// Enregistre le repère courant (sans doublon exact position + repère).
  Future<void> saveAddress(SavedAddress address) async {
    final duplicate = savedAddresses.any(
      (a) =>
          a.lat == address.lat &&
          a.lng == address.lng &&
          a.landmark == address.landmark,
    );
    if (duplicate) return;
    savedAddresses.add(address);
    notifyListeners();
    await _persistAddresses();
  }

  /// Réédite le repère d'une adresse enregistrée (crayon du sheet).
  Future<void> renameAddressLandmark(int index, String landmark) async {
    if (index < 0 || index >= savedAddresses.length) return;
    final cleaned = landmark.trim();
    if (cleaned.isEmpty || cleaned.length > 280) return;
    final current = savedAddresses[index];
    savedAddresses[index] = SavedAddress(
      zoneId: current.zoneId,
      landmark: cleaned,
      lat: current.lat,
      lng: current.lng,
    );
    notifyListeners();
    await _persistAddresses();
  }

  Future<void> removeAddress(int index) async {
    if (index < 0 || index >= savedAddresses.length) return;
    savedAddresses.removeAt(index);
    notifyListeners();
    await _persistAddresses();
  }

  // ── Tunnel de confirmation (Infos) — stockage uniquement, aucune logique
  // metier (pas de calcul de remise, pas de validation reseau).
  // NOTE (s20) : `fulfillment` global supprimé — voir `fulfillments` par resto.
  String? contactPhone;
  String? specialInstructions;
  String? promoCode;

  void setContactPhone(String? phone) {
    final cleaned = phone?.trim();
    contactPhone = cleaned == null || cleaned.isEmpty ? null : cleaned;
    notifyListeners();
  }

  void setSpecialInstructions(String? value) {
    final cleaned = value?.trim();
    specialInstructions = cleaned == null || cleaned.isEmpty ? null : cleaned;
    notifyListeners();
  }

  void setPromoCode(String? value) {
    final cleaned = value?.trim().toUpperCase();
    promoCode = cleaned == null || cleaned.isEmpty ? null : cleaned;
    notifyListeners();
  }

  // ── Favoris (locaux au prototype) ─────────────────────────────────────────
  final Set<String> favoriteRestaurantIds = {};
  final Set<String> favoriteDishIds = {};

  bool isFavoriteRestaurant(String id) => favoriteRestaurantIds.contains(id);
  bool isFavoriteDish(String id) => favoriteDishIds.contains(id);

  void toggleFavoriteRestaurant(String id) {
    favoriteRestaurantIds.contains(id)
        ? favoriteRestaurantIds.remove(id)
        : favoriteRestaurantIds.add(id);
    notifyListeners();
  }

  void toggleFavoriteDish(String id) {
    favoriteDishIds.contains(id)
        ? favoriteDishIds.remove(id)
        : favoriteDishIds.add(id);
    notifyListeners();
  }

  // ── Avis restaurants (s17, prototype local) ──────────────────────────────
  // Comptes uniquement (invités exclus, non-goal) ; un avis par compte+resto
  // (réécriture) ; simple signal, aucune conséquence auto (BR-10).
  final Map<String, List<RestaurantReview>> restaurantReviews = {};

  List<RestaurantReview> reviewsOf(String restaurantId) =>
      List.unmodifiable(restaurantReviews[restaurantId] ?? const []);

  double? averageStars(String restaurantId) {
    final reviews = restaurantReviews[restaurantId];
    if (reviews == null || reviews.isEmpty) return null;
    final sum = reviews.fold(0, (s, r) => s + r.stars);
    return sum / reviews.length;
  }

  /// Dépose (ou réécrit) l'avis du compte courant. No-op si invité.
  void rateRestaurant(
    String restaurantId, {
    required int stars,
    String? comment,
  }) {
    final phone = accountPhone;
    if (phone == null) return;
    final clamped = stars.clamp(1, 5);
    final cleaned = comment?.trim() ?? '';
    final list = restaurantReviews.putIfAbsent(restaurantId, () => []);
    list.removeWhere((r) => r.accountPhone == phone);
    list.add(
      RestaurantReview(
        accountPhone: phone,
        stars: clamped,
        comment: cleaned.length > 280 ? cleaned.substring(0, 280) : cleaned,
        at: DateTime.now(),
      ),
    );
    notifyListeners();
  }

  // ── Panier multi-restos (s20) : lignes plates porteuses du resto,
  // groupement dérivé — JAMAIS de vidage au changement de restaurant ────────
  final List<CartLine> cartLines = [];

  /// Ids des restaurants du panier, dans l'ordre d'ajout.
  List<String> get cartRestaurantIds {
    final ids = <String>[];
    for (final line in cartLines) {
      if (!ids.contains(line.restaurantId)) ids.add(line.restaurantId);
    }
    return ids;
  }

  List<CartLine> linesByRestaurant(String restaurantId) => cartLines
      .where((l) => l.restaurantId == restaurantId)
      .toList(growable: false);

  int subtotalXofByRestaurant(String restaurantId) =>
      linesByRestaurant(restaurantId).fold(0, (sum, l) => sum + l.totalXof);

  int countByRestaurant(String restaurantId) =>
      linesByRestaurant(restaurantId).fold(0, (sum, l) => sum + l.quantity);

  /// Nombre total de plats, tous restaurants confondus.
  int get totalItemCount => cartLines.fold(0, (sum, l) => sum + l.quantity);

  int get cartCount => totalItemCount;

  /// Somme des sous-totaux de tous les restaurants (hors livraison).
  int get grandTotalXof =>
      cartRestaurantIds.fold(0, (sum, id) => sum + subtotalXofByRestaurant(id));

  int get cartSubtotalXof => grandTotalXof;
  bool get cartEmpty => cartLines.isEmpty;

  /// Récapitulatif unifié pour le checkout : UN montant prélevé, N groupes.
  /// Fee par groupe = calculée si pin connu, sinon 0 (jamais de fee inventée ;
  /// le tunnel recalcule avant paiement).
  MultiRestaurantCheckoutSummary get checkoutSummary {
    final groups =
        <
          ({
            RestaurantModel restaurant,
            List<CartLine> lines,
            int subtotalXof,
            int feeXof,
            int minOrderXof,
          })
        >[];
    for (final id in cartRestaurantIds) {
      final restaurant = Catalog.restaurantById(id);
      if (restaurant == null) continue;
      groups.add((
        restaurant: restaurant,
        lines: linesByRestaurant(id),
        subtotalXof: subtotalXofByRestaurant(id),
        feeXof: deliveryFees[id] ?? 0,
        minOrderXof: restaurant.minOrderXof,
      ));
    }
    return MultiRestaurantCheckoutSummary(
      groups: groups,
      totalItemsCount: totalItemCount,
      totalFoodXof: grandTotalXof,
      totalDeliveryFeeXof: groups.fold(0, (sum, g) => sum + g.feeXof),
    );
  }

  bool get cartHasUnavailable => cartLines.any((line) {
    final item = Catalog.itemById(line.itemId);
    return item != null && !item.available;
  });

  /// Ajoute SANS réinitialiser les autres restaurants (s20).
  void addLine(MenuItemModel item, {int quantity = 1, String? note}) {
    final cleaned = note?.trim();
    final index = cartLines.indexWhere((l) => l.itemId == item.id);
    if (index >= 0) {
      cartLines[index] = cartLines[index].copyWith(
        quantity: cartLines[index].quantity + quantity,
        note: cleaned != null && cleaned.isNotEmpty ? cleaned : null,
      );
    } else {
      cartLines.add(
        CartLine(
          itemId: item.id,
          restaurantId: item.restaurantId,
          name: item.name,
          priceXof: item.priceXof,
          quantity: quantity,
          photoAsset: item.photoAsset,
          note: cleaned != null && cleaned.isNotEmpty ? cleaned : null,
        ),
      );
    }
    notifyListeners();
  }

  void setLineQuantity(String itemId, int quantity) {
    if (quantity <= 0) {
      cartLines.removeWhere((l) => l.itemId == itemId);
    } else {
      final index = cartLines.indexWhere((l) => l.itemId == itemId);
      if (index >= 0) {
        cartLines[index] = cartLines[index].copyWith(quantity: quantity);
      }
    }
    if (cartLines.isEmpty) {
      clearDeliveryGate();
      fulfillments.clear();
    }
    notifyListeners();
  }

  void setLineNote(String itemId, String? note) {
    final index = cartLines.indexWhere((l) => l.itemId == itemId);
    if (index < 0) return;
    final cleaned = note?.trim();
    cartLines[index] = cartLines[index].copyWith(
      note: cleaned != null && cleaned.isNotEmpty ? cleaned : null,
      clearNote: cleaned == null || cleaned.isEmpty,
    );
    notifyListeners();
  }

  /// Miroir du panier migré (CartCubit). Les écrans non encore migrés lisent
  /// ce miroir ; le pont `AppStateCartBridge` le tient à jour sans introduire
  /// de dépendance `core/` → `features/`.
  void syncCartLines(List<CartLine> lines) {
    cartLines
      ..clear()
      ..addAll(lines);
    if (cartLines.isEmpty) {
      clearDeliveryGate();
      fulfillments.clear();
    }
    notifyListeners();
  }

  /// Vidage après commande réussie (ou geste explicite de l'utilisateur).
  void clearCart() => syncCartLines(const <CartLine>[]);

  // ── Commandes + simulation checkpoints (FR-08) ────────────────────────────
  final List<OrderModel> orders = [];
  int _orderSeq = 0;

  /// Seuils de progression simulee (secondes apres la commande).
  /// `pickup` saute `onTheWay` : le client recupere lui-meme (s15).
  static const _schedule = <OrderStatus, int>{
    OrderStatus.accepted: 6,
    OrderStatus.preparing: 14,
    OrderStatus.ready: 26,
    OrderStatus.onTheWay: 34,
    OrderStatus.delivered: 46,
  };

  /// UN règlement (simulé) → N commandes, une par restaurant, chacune avec
  /// sa fee (0 en retrait), le même landmark et les mêmes checkpoints.
  List<OrderModel> placeOrders({
    required PaymentMode paymentMode,
    String? addressHint,
  }) {
    final created = <OrderModel>[];
    for (final id in cartRestaurantIds) {
      final restaurant = Catalog.restaurantById(id)!;
      _orderSeq += 1;
      created.add(
        OrderModel(
          id: 'order_${DateTime.now().millisecondsSinceEpoch}_$_orderSeq',
          restaurantId: restaurant.id,
          restaurantName: restaurant.name,
          lines: List.of(linesByRestaurant(id)),
          paymentMode: fulfillmentOf(id) == FulfillmentMode.pickup
              ? PaymentMode.pickup
              : paymentMode,
          deliveryFeeXof: feeFor(id),
          placedAt: DateTime.now(),
          checkpoints: [
            OrderCheckpoint(status: OrderStatus.placed, at: DateTime.now()),
          ],
          addressHint: addressHint ?? deliveryLandmark,
        ),
      );
    }
    for (final order in created.reversed) {
      orders.insert(0, order);
    }
    clearCart();
    return created;
  }

  OrderModel? orderById(String id) {
    for (final order in orders) {
      if (order.id == id) return order;
    }
    return null;
  }

  void _tick() {
    var changed = false;
    for (var i = 0; i < orders.length; i++) {
      final order = orders[i];
      final status = order.status;
      if (status == OrderStatus.delivered || status == OrderStatus.declined) {
        continue;
      }
      final elapsed = DateTime.now().difference(order.placedAt).inSeconds;
      final isPickup = order.paymentMode == PaymentMode.pickup;
      for (final entry in _schedule.entries) {
        if (isPickup && entry.key == OrderStatus.onTheWay) continue;
        if (status.index >= entry.key.index) continue;
        if (elapsed >= entry.value) {
          orders[i] = OrderModel(
            id: order.id,
            restaurantId: order.restaurantId,
            restaurantName: order.restaurantName,
            lines: order.lines,
            paymentMode: order.paymentMode,
            deliveryFeeXof: order.deliveryFeeXof,
            placedAt: order.placedAt,
            checkpoints: [
              ...order.checkpoints,
              OrderCheckpoint(status: entry.key, at: DateTime.now()),
            ],
            addressHint: order.addressHint,
          );
          changed = true;
        }
        break; // un checkpoint par tick — la verite avance d'une etape a la fois
      }
    }
    if (changed) notifyListeners();
  }

  @override
  void dispose() {
    _simTimer?.cancel();
    super.dispose();
  }
}
