import 'package:equatable/equatable.dart';

/// Compteurs globaux renvoyés par `GET /admin/overview`.
/// Dart pur ; les montants restent des entiers XOF.
class AdminOverview extends Equatable {
  const AdminOverview({
    required this.restaurants,
    required this.menuItems,
    required this.users,
    required this.ordersByStatus,
    required this.deliveredRevenueXof,
  });

  final int restaurants;
  final int menuItems;
  final int users;
  final Map<String, int> ordersByStatus;
  final int deliveredRevenueXof;

  int countFor(String status) => ordersByStatus[status] ?? 0;

  @override
  List<Object?> get props => [
    restaurants,
    menuItems,
    users,
    ordersByStatus,
    deliveredRevenueXof,
  ];
}
