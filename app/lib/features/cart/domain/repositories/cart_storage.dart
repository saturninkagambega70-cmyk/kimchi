import '../entities/cart_line.dart';

/// Persistance locale du panier — contrat Dart pur (ni Flutter, ni Dio).
///
/// Les écrans restent vifs grâce au [CartCubit] ; ce contrat ne sert qu'à
/// restaurer les lignes au démarrage et à les réécrire après chaque geste.
abstract interface class CartStorage {
  Future<List<CartLine>> load();

  Future<void> save(List<CartLine> lines);
}
