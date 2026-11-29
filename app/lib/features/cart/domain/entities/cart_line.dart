import 'package:equatable/equatable.dart';

/// Ligne de panier — Dart pur : ni Flutter, ni Dio, ni JSON.
///
/// Le montant est toujours un entier XOF : `priceXof * quantity`. Le prix est
/// un instantané affiché ; l'API recalcule les prix serveur à la commande.
class CartLine extends Equatable {
  const CartLine({
    required this.itemId,
    required this.restaurantId,
    required this.name,
    required this.priceXof,
    required this.quantity,
    required this.photo,
    this.note,
  });

  /// Construit une ligne depuis un instantané de plat (aucune dépendance UI).
  /// Les montants restent des entiers XOF ; le serveur recalcule les prix.
  factory CartLine.fromItemSnapshot({
    required String itemId,
    required String restaurantId,
    required String name,
    required int priceXof,
    String? photo,
    int quantity = 1,
    String? note,
  }) {
    return CartLine(
      itemId: itemId,
      restaurantId: restaurantId,
      name: name,
      priceXof: priceXof,
      quantity: quantity,
      photo: photo,
      note: note,
    );
  }

  final String itemId;
  final String restaurantId;
  final String name;
  final int priceXof;
  final int quantity;
  final String? photo;
  final String? note;

  int get totalXof => priceXof * quantity;

  CartLine copyWith({int? quantity, String? note, bool clearNote = false}) {
    return CartLine(
      itemId: itemId,
      restaurantId: restaurantId,
      name: name,
      priceXof: priceXof,
      quantity: quantity ?? this.quantity,
      photo: photo,
      note: clearNote ? note : (note ?? this.note),
    );
  }

  Map<String, Object?> toJson() => {
    'itemId': itemId,
    'restaurantId': restaurantId,
    'name': name,
    'priceXof': priceXof,
    'quantity': quantity,
    'photo': photo,
    'note': note,
  };

  static CartLine? fromJson(Map<String, Object?> json) {
    final itemId = json['itemId'];
    final restaurantId = json['restaurantId'];
    final name = json['name'];
    final price = json['priceXof'];
    final qty = json['quantity'];
    if (itemId is! String ||
        restaurantId is! String ||
        name is! String ||
        price is! num ||
        qty is! num) {
      return null;
    }
    final photo = json['photo'];
    final note = json['note'];
    return CartLine(
      itemId: itemId,
      restaurantId: restaurantId,
      name: name,
      priceXof: price.toInt(),
      quantity: qty.toInt(),
      photo: photo is String ? photo : null,
      note: note is String && note.isNotEmpty ? note : null,
    );
  }

  @override
  List<Object?> get props => [
    itemId,
    restaurantId,
    name,
    priceXof,
    quantity,
    photo,
    note,
  ];
}
