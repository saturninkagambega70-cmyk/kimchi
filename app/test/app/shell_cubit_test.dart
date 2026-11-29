import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/app/shell_cubit.dart';

/// Shell 5 onglets : source unique de l'onglet actif pour le routeur et les
/// tests widget sans routeur. Aucune logique métier, seulement des bornes.
void main() {
  test('état initial : accueil et cinq chemins stables', () {
    final cubit = ShellCubit();
    addTearDown(cubit.close);

    expect(cubit.state, ShellCubit.tabHome);
    expect(ShellCubit.paths, [
      '/home',
      '/search',
      '/orders',
      '/favorites',
      '/account',
    ]);
    expect(
      List.generate(ShellCubit.paths.length, ShellCubit.pathOf),
      ShellCubit.paths,
    );
  });

  test('constructeur : index initial ramené dans les bornes', () {
    final tooBig = ShellCubit(42);
    final tooSmall = ShellCubit(-10);
    addTearDown(tooBig.close);
    addTearDown(tooSmall.close);

    expect(tooBig.state, ShellCubit.tabAccount);
    expect(tooSmall.state, ShellCubit.tabHome);
  });

  blocTest<ShellCubit, int>(
    'goToTab : émet le nouvel onglet, ignore un onglet déjà actif',
    build: ShellCubit.new,
    act: (cubit) {
      cubit.goToTab(ShellCubit.tabHome);
      cubit.goToTab(ShellCubit.tabSearch);
      cubit.goToTab(ShellCubit.tabSearch);
      cubit.goToTab(ShellCubit.tabAccount);
    },
    expect: () => [ShellCubit.tabSearch, ShellCubit.tabAccount],
    verify: (cubit) => expect(cubit.state, ShellCubit.tabAccount),
  );

  blocTest<ShellCubit, int>(
    'goToTab : index hors bornes clampé, sans état redondant',
    build: ShellCubit.new,
    act: (cubit) {
      cubit.goToTab(99);
      cubit.goToTab(-3);
      cubit.goToTab(-1);
    },
    expect: () => [ShellCubit.tabAccount, ShellCubit.tabHome],
    verify: (cubit) => expect(cubit.state, ShellCubit.tabHome),
  );

  test('pathOf : clamp aussi un index hors bornes', () {
    expect(ShellCubit.pathOf(99), '/account');
    expect(ShellCubit.pathOf(-1), '/home');
  });
}
