# Kimchi — Rapport de projet (M4)

> Projet de classe **Advanced Mobile Development** — application de livraison de
> repas (marketplace client / restaurant / admin) à Ouagadougou. Ce rapport est
> la source Markdown de `docs/report.pdf`.

## 1. Contexte et objectifs

Commander un repas à Ouagadougou passe encore par WhatsApp et des échanges
informels : catalogue peu fiable, aucune traçabilité de la commande, paiement
opaque. **Kimchi** est une marketplace mobile qui met en relation clients,
restaurants et livraisons avec un suivi **honnête** de la commande.

Objectifs du projet book couverts :

- une application Flutter en **BLoC / Clean Architecture** (et non Provider) ;
- une **API REST** Node.js/Express/MongoDB avec TypeScript strict et Zod ;
- au moins **trois ressources liées** : restaurants → menuItems → orders →
  favorites/addresses ;
- **authz** par rôle et par objet (`customer` / `restaurant` / `admin`) ;
- une **feature avancée** livrée : i18n FR/EN (la carte GPS en est une seconde) ;
- déploiement HTTPS, tests, CI et livrables de soutenance.

## 2. Produit et parcours

Le visiteur choisit une zone, parcourt les restaurants ouverts, recherche un
plat, consulte le menu par catégories et compose un panier : cette navigation
est **publique**. Deux parcours de commande sont valides et documentés :

1. créer son compte puis commander (`POST /auth/register` puis `POST /orders`
   avec Bearer JWT) ;
2. commander d'abord en invité (`POST /orders/guest`, public, avec `contactName`
   et `contactPhone` obligatoires), recevoir un jeton opaque `X-Guest-Token`
   (hashé côté serveur) pour suivre (`GET /orders/guest/:id`) et annuler
   (`POST /orders/guest/:id/cancel`), puis créer un compte et rattacher ces
   commandes avec `POST /auth/claim` (Bearer + `{guestTokens:[...]}`).

Le compte reste nécessaire pour les favoris, les adresses, les notations et
pour retrouver tout l'historique après récupération. Les inscriptions clientes
sont libres. Le tunnel de commande enchaîne adresse → contact → paiement
(espèces / mobile money **simulé et marqué démo**) → confirmation ; les prix
sont toujours recalculés côté serveur depuis `menuItems`.

Le suivi repose sur des checkpoints horodatés réels renvoyés par l'API :
`placed → accepted → preparing → ready → picked_up → delivered`, avec
`cancelled` depuis `placed` (client) ou `accepted` (restaurant, avec motif).
Aucun statut ni position GPS n'est inventé côté client (FR-08).

L'espace restaurateur affiche la file des commandes de **son** restaurant et
fait avancer les statuts ; l'espace admin affiche compteurs et CA livré.

## 3. Architecture

### API (`api/`)

- Express 5, Mongoose, TypeScript strict (`exactOptionalPropertyTypes`,
  `noUncheckedIndexedAccess`), Zod `.strict()` sur tout body/query/params.
- Modules par ressource : `auth`, `catalog`, `orders`, `social`, `admin`, plus
  `middleware/`, `lib/` (db, erreurs) et un seed idempotent.
- Format d'erreur unique `{ error: { code, message, details? } }` ; liste
  paginée `{ data, meta { page, limit, total } }`, `limit ≤ 50`.
- Montants en **XOF entiers**, jamais de flottant.

### App (`app/`)

- `core/` : `Result<T,Failure>`, `ApiClient` Dio, interceptor de refresh avec
  file `Completer` (un seul refresh pour N 401 concurrents), `TokenStorage`
  (`flutter_secure_storage`), cache SharedPreferences, thème et i18n.
- `features/<f>/{domain,data,presentation}` : le `domain/` est pur Dart (ni
  Flutter ni Dio), le mapping `Failure` se fait une seule fois dans `data/`.
- `get_it` comme composition root (`injection.dart`), `go_router` avec guard
  auth et `StatefulShellRoute` à 5 onglets, shell largeur 430 px.
- UI figée : thème Kimchi, `PressScale`/`Stagger`/`EmptyState`, aucune couleur
  littérale, toutes les chaînes passent par `t('cle')`.

## 4. Sécurité et autorisation

- Argon2id pour les mots de passe ; JWT access 15 min ; refresh token 30 j
  **hashé SHA-256** dans une collection `sessions`, rotation à chaque refresh,
  réutilisation d'un token révoqué → révocation de toute la chaîne.
- `helmet`, rate-limit sur `/auth/*`, body limit 100 ko, validation `ObjectId`.
- Jamais de confiance dans le body pour l'identité : `customerId` /
  `restaurantId` proviennent du JWT. Ressource d'autrui → **404** (pas 403) pour
  ne pas révéler son existence.
- Prix des commandes **recalculés serveur** depuis `menuItems` ; la machine à
  états pure `canTransition()` est le seul chemin de changement de statut.
- Le jeton de commande invité `X-Guest-Token` est opaque et **hashé côté
  serveur** : il n'autorise que le suivi et l'annulation de la commande
  invitée, jamais l'accès au compte d'autrui.

## 5. Fonctionnalités avancées

### i18n FR/EN (feature avancée livrée)

`assets/i18n/fr.json` est la source de vérité ; `en.json` en est la traduction
complète (728 clés, placeholders vérifiés par test). `LocaleCubit` +
`LocaleStorage` permettent un switch **runtime** persistant dans
**Profil → Langue** ; `MaterialApp` se reconstruit au changement. Dates, montants
XOF, notes et distances sont formatés via `intl`.

### Carte GPS

Sélection du point de livraison sur carte avec géolocalisation (`geolocator`),
repère sauvegardé avec l'adresse ; la distance de livraison est calculée côté
domaine (haversine) et affichée de façon localisée. Aucun suivi de coursier en
temps réel n'est simulé.

## 6. Qualité et vérification

- API : `npm run typecheck` sans erreur ; tests Vitest unitaires et
  intégration MongoDB en mémoire (auth, authz, transitions, CRUD menu).
- App : `flutter analyze` propre, `dart format` conforme à la CI,
  **207 tests** verts dont un `bloc_test` par bloc (succès + échec), des tests
  de parité des catalogues i18n et des tests widget des parcours.
- CI GitHub Actions : jobs `api` et `app` sur chaque PR, incluant format,
  analyze et tests.
- Transformers délibérés : `debounce(300ms)` sur la recherche ; cache-then-network
  sur `/restaurants` ; optimistic update + rollback sur favoris et panier.

## 7. Déploiement et démonstration

- API : `https://kimchi-api-5jn7.onrender.com` (Render + MongoDB Atlas),
  `GET /health` → `db: connected`, base seedée (zones, Chez Awa, Le Baobab,
  menus, 3 comptes de test).
- Comptes de démo : `client@kimchi.bf` / `Client1234!` (customer),
  `chezawa@kimchi.bf` / `Resto1234!` (restaurant),
  `admin@kimchi.bf` / `Admin1234!` (admin).
- App : `flutter run --dart-define=API_URL=https://kimchi-api-5jn7.onrender.com`
  ; APK release signé v2 conservé pour le tag `v1.0.0`.

## 8. Limites connues (honnêteté produit)

- Paiement mobile money simulé, jamais branché sur un opérateur réel.
- Pas de coursier localisé dans le MVP : le passage `picked_up → delivered`
  est un checkpoint serveur, pas une position GPS suivie.
- Carte à ancre de zone fixe, pas de tracking live.
- Installation et démo sur téléphone physique restent à réaliser par un
  membre de l'équipe disposant d'un appareil Android connecté.
- Vidéo de démonstration (≤ 3 min) et tag `v1.0.0` en attente de cette démo.

## 9. Migration Provider → BLoC

La migration a été **feature par feature**, jamais en big-bang, avec
`flutter analyze` et les tests verts à chaque étape :

| Étape | Contenu livré |
|---|---|
| Socle | `Result`/`Failure`, `ApiClient` Dio, refresh interceptor, `get_it`, `go_router`, thème conservé |
| Auth | `AuthBloc`, écrans login/register, guard de routes, tokens sécurisés |
| Catalogue | `CatalogBloc`, `SearchBloc` (debounce), cache-then-network, zones |
| Restaurant / plat | `RestaurantBloc`, `ItemBloc`, menu par catégories, avis locaux |
| Panier / checkout | `CartCubit` persistant et optimiste, `CheckoutBloc`, erreurs 422 par champ |
| Commandes | `OrdersBloc`, `OrderDetailBloc` (polling), checkpoints réels |
| Social / compte | `FavoritesBloc` (optimistic + rollback), `AccountBloc`, adresses |
| Espaces | restaurant et admin, authz objet et rôle |
| i18n | catalogues FR/EN, `LocaleCubit`, formats `intl` |

L'ancien `AppState` n'est plus utilisé par les écrans ni par la navigation :
les blocs par feature en sont la source unique.

## 10. Principaux endpoints

Base `/api/v1` ; `/health` à la racine. Liste : `{ data, meta }`.

| Domaine | Endpoints |
|---|---|
| Auth | `POST /auth/register`, `/auth/login`, `/auth/refresh`, `/auth/logout`, `POST /auth/claim` (récupération des commandes invitées) |
| Catalogue | `GET /zones`, `GET /restaurants`, `GET /restaurants/:id` |
| Restaurant | `PATCH /restaurants/:id`, CRUD `/menu/categories`, `/menu/items` |
| Social | `GET/POST/DELETE /favorites`, `/addresses` |
| Commandes | `POST /orders` (compte, Bearer), `GET /orders`, `GET /orders/:id`, `PATCH /:id/status`, `POST /:id/cancel`, `POST /:id/rating` |
| Commandes invitées | `POST /orders/guest`, `GET /orders/guest/:id`, `POST /orders/guest/:id/cancel` (jeton opaque `X-Guest-Token`) |
| Admin | `GET /admin/overview`, `PATCH /admin/restaurants/:id` |

## 11. Jeu de tests et CI

| Couche | Vérification |
|---|---|
| API | typecheck strict, Vitest unitaires + intégration MongoDB mémoire (authz, transitions, CRUD) |
| Blocs | `bloc_test` pour chaque Bloc/Cubit, succès et échec (41 tests dédiés) |
| UI | tests widget des parcours, overflow 390/440 px, navigation, i18n, map |
| i18n | parité des clés et placeholders FR/EN, switch runtime, persistance |
| Format | `dart format --set-exit-if-changed` dans la CI |

La CI GitHub Actions expose deux jobs (`api`, `app`) et s'exécute sur chaque
pull request. Le build Android est réalisé avec
`flutter build apk --release --dart-define=API_URL=https://kimchi-api-5jn7.onrender.com`.

## 12. Commandes de reproduction

```bash
# API locale
cd api && cp .env.example .env && npm install && npm run dev
npm run typecheck && npm test && npm run seed

# App
cd app && flutter pub get
flutter run --dart-define=API_URL=https://kimchi-api-5jn7.onrender.com
flutter analyze && dart format --set-exit-if-changed lib test && flutter test

# Livrables PDF
pandoc docs/design.md -o /tmp/design.html   # puis LibreOffice -> PDF
```

## 13. Conclusion

Le socle demandé par le project book est livré : API sécurisée et déployée,
app Flutter BLoC aux parcours complets, trois rôles avec authz objet, feature
avancée i18n FR/EN, GPS, tests et CI verts. Les derniers jalons sont
essentiellement des actions humaines (installation sur appareil réel, vidéo,
tag) et la rédaction des slides de soutenance.
