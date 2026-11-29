import 'package:equatable/equatable.dart';

/// Réglages exploitables d'un restaurant (espace restaurant / admin).
/// Dart pur : ni Flutter, ni Dio. Les montants sont des entiers XOF.
class RestaurantOperation extends Equatable {
  const RestaurantOperation({
    required this.id,
    required this.name,
    required this.acceptingOrders,
    required this.minOrderXof,
  });

  final String id;
  final String name;
  final bool acceptingOrders;
  final int minOrderXof;

  RestaurantOperation copyWith({
    String? id,
    String? name,
    bool? acceptingOrders,
    int? minOrderXof,
  }) => RestaurantOperation(
    id: id ?? this.id,
    name: name ?? this.name,
    acceptingOrders: acceptingOrders ?? this.acceptingOrders,
    minOrderXof: minOrderXof ?? this.minOrderXof,
  );

  @override
  List<Object?> get props => [id, name, acceptingOrders, minOrderXof];
}
