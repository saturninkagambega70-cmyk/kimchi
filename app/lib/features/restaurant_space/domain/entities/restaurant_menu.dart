import 'package:equatable/equatable.dart';

/// Catalogue du restaurant — entités pures (aucun Dart UI, aucun Dio).
/// Les identifiants et le `restaurantId` viennent toujours du JWT côté API :
/// ces entités ne portent pas de `restaurantId` modifiable par l'UI.

final class MenuCategory extends Equatable {
  const MenuCategory({
    required this.id,
    required this.name,
    this.sortOrder = 0,
    this.active = true,
  });

  final String id;
  final String name;
  final int sortOrder;
  final bool active;

  MenuCategory copyWith({String? name, int? sortOrder, bool? active}) =>
      MenuCategory(
        id: id,
        name: name ?? this.name,
        sortOrder: sortOrder ?? this.sortOrder,
        active: active ?? this.active,
      );

  @override
  List<Object?> get props => [id, name, sortOrder, active];
}

final class MenuItem extends Equatable {
  const MenuItem({
    required this.id,
    required this.categoryId,
    required this.name,
    required this.priceXof,
    this.description,
    this.photo,
    this.available = true,
  });

  final String id;
  final String categoryId;
  final String name;
  final int priceXof;
  final String? description;
  final String? photo;
  final bool available;

  MenuItem copyWith({
    String? categoryId,
    String? name,
    int? priceXof,
    String? description,
    String? photo,
    bool? available,
    bool clearDescription = false,
    bool clearPhoto = false,
  }) => MenuItem(
    id: id,
    categoryId: categoryId ?? this.categoryId,
    name: name ?? this.name,
    priceXof: priceXof ?? this.priceXof,
    description: clearDescription ? null : description ?? this.description,
    photo: clearPhoto ? null : photo ?? this.photo,
    available: available ?? this.available,
  );

  @override
  List<Object?> get props => [
    id,
    categoryId,
    name,
    priceXof,
    description,
    photo,
    available,
  ];
}

/// Données saisies pour un plat. Le prix reste un entier XOF : jamais de
/// décimal, jamais de prix envoyé par le client pour une commande.
final class MenuItemInput extends Equatable {
  const MenuItemInput({
    required this.categoryId,
    required this.name,
    required this.priceXof,
    this.description,
    this.photo,
    this.available = true,
  });

  final String categoryId;
  final String name;
  final int priceXof;
  final String? description;
  final String? photo;
  final bool available;

  Map<String, dynamic> toBody() => <String, dynamic>{
    'categoryId': categoryId,
    'name': name.trim(),
    'priceXof': priceXof,
    'available': available,
    if (description != null && description!.trim().isNotEmpty)
      'description': description!.trim(),
    if (photo != null && photo!.trim().isNotEmpty) 'photo': photo!.trim(),
  };

  @override
  List<Object?> get props => [
    categoryId,
    name,
    priceXof,
    description,
    photo,
    available,
  ];
}
