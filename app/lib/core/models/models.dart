/// Modeles du domaine client — portes depuis `kimchi-client-web/src/db/schema.ts`
library;

/// et `src/lib/domain/*`. Prototype mobile : tout en memoire, meme vocabulaire.

/// Zone de livraison (s03) — ancre nommee choisie par l'invite, pas un GPS.
class ClientZone {
  const ClientZone({required this.id, required this.lat, required this.lng});

  final String id;
  final double lat;
  final double lng;

  /// Label depuis le catalogue FR (`client.zones.<id>`).
  String get label => _zoneLabel(id);
}

String _zoneLabel(String id) {
  // Evite une dependance i18n dans le modele pur ; les ecrans utilisent
  // `t('client.zones.$id')` directement.
  switch (id) {
    case 'ouaga-2000':
      return 'Ouaga 2000';
    case 'centre-ville':
      return 'Centre-ville';
    case 'gounghin':
      return 'Gounghin';
  }
  return id;
}

/// Categorie du menu d'un restaurant.
class MenuCategoryModel {
  const MenuCategoryModel({
    required this.id,
    required this.restaurantId,
    required this.name,
  });

  final String id;
  final String restaurantId;
  final String name;
}

/// Plat (menu item) — entier XOF uniquement (BR-06).
class MenuItemModel {
  const MenuItemModel({
    required this.id,
    required this.restaurantId,
    required this.categoryId,
    required this.name,
    required this.description,
    required this.priceXof,
    required this.available,
    required this.photoAsset,
    this.ingredients,
  });

  final String id;
  final String restaurantId;
  final String categoryId;
  final String name;
  final String description;
  final int priceXof;
  final bool available;
  final String? photoAsset;
  final List<String>? ingredients;
}

/// Restaurant (seed s01 : Chez Awa, Le Baobab).
class RestaurantModel {
  const RestaurantModel({
    required this.id,
    required this.name,
    required this.zoneId,
    required this.zoneCenterLat,
    required this.zoneCenterLng,
    required this.zoneRadiusKm,
    required this.minOrderXof,
    required this.prepTimeMin,
    required this.photos,
    required this.openHourMinutes,
    required this.closeHourMinutes,
    required this.pickupEnabled,
    required this.fullCodEnabled,
    this.phoneE164,
    this.deliveryFeeXof,
  });

  final String id;
  final String name;
  final String zoneId;

  /// Centre + rayon de zone (seed) — gate livraison s04 / BR-01.
  final double zoneCenterLat;
  final double zoneCenterLng;
  final double zoneRadiusKm;

  /// Zone de livraison couverte (prototype : une zone par restaurant).
  final int minOrderXof;
  final int prepTimeMin;
  final List<String> photos;

  /// Ouverture 08:00–22:00 tous les jours (seed FULL_WEEK).
  final int openHourMinutes; // 8 * 60
  final int closeHourMinutes; // 22 * 60
  final bool pickupEnabled;
  final bool fullCodEnabled;

  /// Téléphone E.164 du restaurant (ex: `+22670123456`). Null = section
  /// téléphone masquée — jamais de numéro inventé (seed à renseigner).
  final String? phoneE164;

  /// Frais de livraison de la zone active (API). Null = palier de base du
  /// prototype (`deliveryFee(0)`) quand le catalogue legacy est utilisé.
  final int? deliveryFeeXof;

  /// Ouvert maintenant — pilote la puce Ouvert/Ferme (AC4 : les horaires
  /// fermes ne retirent pas le restaurant de la liste).
  bool openNow(DateTime now) {
    final minutes = now.hour * 60 + now.minute;
    return minutes >= openHourMinutes && minutes < closeHourMinutes;
  }
}

/// Repère enregistré (s04, logique Quartier + Repère — jamais d'adresse
/// postale : pas de rue, pas de numéro). Stocké localement (prototype).
class SavedAddress {
  const SavedAddress({
    required this.zoneId,
    required this.landmark,
    required this.lat,
    required this.lng,
  });

  /// Quartier/zone au moment de l'enregistrement (`client.zones.*`).
  final String zoneId;

  /// Indication visuelle rédigée par l'usager (ex. « Face à la pharmacie »).
  final String landmark;
  final double lat;
  final double lng;

  Map<String, Object> toJson() => {
    'zoneId': zoneId,
    'landmark': landmark,
    'lat': lat,
    'lng': lng,
  };

  static SavedAddress? fromJson(Map<String, Object?> json) {
    final zoneId = json['zoneId'];
    final landmark = json['landmark'];
    final lat = json['lat'];
    final lng = json['lng'];
    if (zoneId is! String || landmark is! String) return null;
    if (lat is! num || lng is! num) return null;
    return SavedAddress(
      zoneId: zoneId,
      landmark: landmark,
      lat: lat.toDouble(),
      lng: lng.toDouble(),
    );
  }
}

/// Avis restaurant (s17, prototype local) — un par compte+resto (réécriture),
/// comptes uniquement (les invités ne notent pas). Aucune conséquence auto
/// (BR-10) : simple signal stocké en mémoire en attendant le backend.
class RestaurantReview {
  const RestaurantReview({
    required this.accountPhone,
    required this.stars,
    required this.comment,
    required this.at,
  });

  /// Téléphone du compte auteur (identité du prototype, BR-09).
  final String accountPhone;

  /// Note 1–5.
  final int stars;

  /// Commentaire (280 car. max, convention app), peut être vide.
  final String comment;

  /// Horodatage réel de dépôt.
  final DateTime at;
}

/// Ligne de panier (multi-restos : chaque ligne porte son `restaurantId` —
/// le groupement par restaurant est dérivé dans `AppState`, jamais de vidage
/// au changement de restaurant).
class CartLine {
  const CartLine({
    required this.itemId,
    required this.restaurantId,
    required this.name,
    required this.priceXof,
    required this.quantity,
    required this.photoAsset,
    this.note,
  });

  final String itemId;

  /// Restaurant d'origine du plat — clé de groupement du panier.
  final String restaurantId;
  final String name;
  final int priceXof;
  final int quantity;
  final String? photoAsset;
  final String? note;

  CartLine copyWith({int? quantity, String? note, bool clearNote = false}) =>
      CartLine(
        itemId: itemId,
        restaurantId: restaurantId,
        name: name,
        priceXof: priceXof,
        quantity: quantity ?? this.quantity,
        photoAsset: photoAsset,
        note: clearNote ? note : (note ?? this.note),
      );

  int get totalXof => priceXof * quantity;
}

/// Mode de paiement au checkout (s06 prepaye mobile money · s14 COD · s15 retrait).
enum PaymentMode { prepaidOrange, prepaidMoov, codFull, codPartial, pickup }

/// Statut de commande — etats checkpoint honnetes uniquement (FR-08 :
/// jamais de fausse carte, jamais de faux statut).
enum OrderStatus {
  placed,
  accepted,
  preparing,
  ready,
  onTheWay,
  delivered,
  declined,

  /// Annulation par le client (`cancelled` côté API), distincte de `declined`
  /// qui reste un refus du restaurant.
  cancelled,
}

/// Checkpoint horodate — la verite serveur affichee telle quelle.
class OrderCheckpoint {
  const OrderCheckpoint({required this.status, required this.at});

  final OrderStatus status;
  final DateTime at;
}

/// Récapitulatif global du panier pour le checkout unifié (s20) — XOF entier
/// uniquement (ADR-003). UN montant prélevé côté client ; la ventilation
/// N-commandes/escrow est backend (cf. `docs/escrow-multi-restaurant.md`).
class MultiRestaurantCheckoutSummary {
  const MultiRestaurantCheckoutSummary({
    required this.groups,
    required this.totalItemsCount,
    required this.totalFoodXof,
    required this.totalDeliveryFeeXof,
  });

  /// Groupes dans l'ordre d'ajout : resto + lignes + sous-total + fee + min.
  final List<
    ({
      RestaurantModel restaurant,
      List<CartLine> lines,
      int subtotalXof,
      int feeXof,
      int minOrderXof,
    })
  >
  groups;
  final int totalItemsCount;
  final int totalFoodXof;

  /// Cumul des fees BR-01 (0 par groupe en retrait ou fee non calculée).
  final int totalDeliveryFeeXof;

  /// Montant unique à prélever côté client.
  int get grandTotalXof => totalFoodXof + totalDeliveryFeeXof;

  /// Chaque restaurant atteint sa commande minimale.
  bool get allMinOrdersMet =>
      groups.every((g) => g.subtotalXof >= g.minOrderXof);
}

class OrderModel {
  const OrderModel({
    required this.id,
    required this.restaurantId,
    required this.restaurantName,
    required this.lines,
    required this.paymentMode,
    required this.deliveryFeeXof,
    required this.placedAt,
    required this.checkpoints,
    this.addressHint,
  });

  final String id;
  final String restaurantId;
  final String restaurantName;
  final List<CartLine> lines;
  final PaymentMode paymentMode;
  final int deliveryFeeXof;
  final DateTime placedAt;
  final List<OrderCheckpoint> checkpoints;
  final String? addressHint;

  int get subtotalXof => lines.fold(0, (sum, line) => sum + line.totalXof);
  int get totalXof => subtotalXof + deliveryFeeXof;

  OrderStatus get status =>
      checkpoints.isEmpty ? OrderStatus.placed : checkpoints.last.status;
  DateTime? operator [](OrderStatus status) {
    for (final checkpoint in checkpoints) {
      if (checkpoint.status == status) return checkpoint.at;
    }
    return null;
  }
}

/// Extension labels i18n des statuts — cle `client.orders.status.*`
/// (`rejected`/`refused` = refus restaurant, `cancelled` = annulation client).
extension OrderStatusI18n on OrderStatus {
  String get labelKey => switch (this) {
    OrderStatus.placed => 'client.orders.status.held',
    OrderStatus.accepted => 'client.orders.status.accepted',
    OrderStatus.preparing => 'client.orders.status.preparing',
    OrderStatus.ready => 'client.orders.status.ready',
    OrderStatus.onTheWay => 'client.orders.status.en_route',
    OrderStatus.delivered => 'client.orders.status.delivered',
    OrderStatus.declined => 'client.orders.status.rejected',
    OrderStatus.cancelled => 'client.orders.status.cancelled',
  };

  /// Les fonds ne sont plus détenus après annulation ou refus.
  bool get fundsHeld =>
      this != OrderStatus.declined && this != OrderStatus.cancelled;
}

/// Cles i18n checkout pour le dernier moyen de paiement (`account.payment`).
extension PaymentModeI18n on PaymentMode {
  String get checkoutKey => switch (this) {
    PaymentMode.prepaidOrange => 'client.checkout.orange',
    PaymentMode.prepaidMoov => 'client.checkout.moov',
    PaymentMode.codFull => 'client.checkout.cod',
    PaymentMode.codPartial => 'client.checkout.codPartial',
    PaymentMode.pickup => 'client.checkout.pickup',
  };
}
