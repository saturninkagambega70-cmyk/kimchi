import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Onglet actif du shell 5 onglets. Remplace l'ancien `AppState.shellTab` :
/// `go_router` pilote le `StatefulNavigationShell`, ce Cubit sert de source
/// unique pour les redirections d'URL courtes et les tests widget montés sans
/// routeur. Aucune logique métier, aucun import Flutter hors BLoC.
final class ShellCubit extends Cubit<int> {
  ShellCubit([int initial = tabHome]) : super(initial.clamp(0, 4));

  static const tabHome = 0;
  static const tabSearch = 1;
  static const tabOrders = 2;
  static const tabFavorites = 3;
  static const tabAccount = 4;

  static const paths = <String>[
    '/home',
    '/search',
    '/orders',
    '/favorites',
    '/account',
  ];

  void goToTab(int index) {
    final next = index.clamp(0, paths.length - 1);
    if (next == state) return;
    emit(next);
  }

  static String pathOf(int index) => paths[index.clamp(0, paths.length - 1)];
}

/// État minimal pour les tests qui vérifient l'onglet actif sans BLoC.
final class ShellState extends Equatable {
  const ShellState(this.index);

  final int index;

  @override
  List<Object?> get props => [index];
}
