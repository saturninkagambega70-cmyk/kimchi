# Kimchi — app mobile (Flutter)

Interface client **Kimchi** : marketplace de livraison de repas
(client / restaurant / admin). UI issue du produit Ribo, adaptée au projet
de classe Advanced Mobile Development.

## Lancer

```bash
flutter pub get
flutter run \
  --dart-define=API_URL=http://localhost:4000
```

## État actuel

Prototype UI-only : catalogue mock local (`lib/core/data/catalog.dart`),
état global Provider (`lib/core/state/app_state.dart`), commandes simulées.

**Refonte en cours** (voir `../docs/plan-adaptation.md`) : BLoC par feature,
`go_router`, `get_it`, Dio + cache-then-network, auth email+mdp — l'UI ne change pas.

## Tests

```bash
flutter analyze   # doit rester clean
flutter test
```
