# Plan d'adaptation — Kimchi comme projet de classe « Advanced Mobile Development »

> Document de cadrage pour transformer Kimchi en livrable du projet de classe
> (Project Book : Flutter + BLoC app · Node.js + Express + MongoDB API ·
> Clean Architecture · monorepo `api/` + `app/`).
> Ce fichier vit dans le repo Kimchi pour référence ; il sera copié dans le
> nouveau repo dédié au projet de classe (`docs/`).

## 0. Décisions actées (2026-11-28)

| Sujet | Décision |
|---|---|
| Repo | **Nouveau repo GitHub dédié** — `api/` + `app/` + `docs/` + `.github/workflows/` à la racine, instructor invité dès M0. Historique git propre (aucun secret legacy). |
| Nom / UI | **Kimchi conservé** — nom, DA (`KimchiTheme`, tokens), i18n FR, écrans et widgets du client Flutter repris tels quels. Seule l'architecture interne et la couche data changent. |
| Auth API | **Email + mot de passe** — register / login / refresh / logout ; hash Argon2id ; access JWT courte durée + refresh token rotatif hashé en base. |
| Rôles app | **Client + restaurant + admin** dans une seule app Flutter (switch de rôle / multi-espace). Pas de coursier dans le MVP noté. |
| Feature avancée | **i18n FR/EN** — catalogue FR existant (`assets/i18n/fr.json`) + ajout `en.json`, switch runtime, dates/nombres localisés. |
| Stack API | Node 24+, Express 5, Mongoose, TypeScript strict, Zod, helmet, rate-limit, Supertest + MongoMemoryServer. |
| Stack app | Flutter stable, `flutter_bloc`, `get_it`, `go_router`, `dio`, `flutter_secure_storage`, `equatable` ; `provider` retiré. |

## 1. Cartographie existant → cible

### API

| Existant Kimchi (`kimchi-web`, Next.js + Drizzle + PostgreSQL + Better Auth) | Cible classe (`api/`, Express + MongoDB) |
|---|---|
| Server actions / route handlers Next | routes → controllers → services → models (un module par ressource) |
| Schéma Drizzle `schema.ts` (599 lignes, ~20 tables) | Schémas Mongoose : `users`, `restaurants`, `menuCategories`, `menuItems`, `orders`, `orderItems`, `zones`, `favorites`, `sessions` (refresh tokens) |
| Better Auth (phone/OTP, org/membership) | JWT maison : email+mdp, Argon2id, refresh rotatif hashé, logout = révocation |
| Règles métier dans `src/lib/domain/*` + state machine commandes | Reprises en services purs testables (transitions de statut, prix, zones) |
| Seed `seed.ts` riche (Chez Awa, Le Baobab…) | `api/src/seed.ts` + script `npm run seed` — comptes par rôle + données démo |
| Monnaie XOF entiers, ledger `settlements` | **Hors scope MVP noté** — pas de ledger en classe ; totals calculés côté serveur |

### App Flutter (`client/ribo-client` → `app/`)

| Actuel (prototype) | Cible classe |
|---|---|
| `AppState` ChangeNotifier fourre-tout (`core/state/app_state.dart`) | Blocs par feature : `AuthBloc`, `CatalogBloc`, `RestaurantBloc`, `CartBloc` (Cubit), `CheckoutBloc`, `OrdersBloc`, `AccountBloc`, `FavoritesBloc` |
| `Catalog` mock en dur (`core/data/catalog.dart`) | Data sources distant (Dio) + cache local ; **cache-then-network** sur la liste restaurants |
| `placeOrder` simulé par timer | `POST /orders` réel ; statuts depuis l'API (polling au MVP ; SSE = bonus possible) |
| `shared_preferences` pour tout | `flutter_secure_storage` (tokens) + cache JSON (listes) |
| `Navigator.push` + `MaterialPageRoute` | `go_router` + `redirect` guard piloté par l'état auth |
| `ChangeNotifierProvider` (provider) | `get_it` + `BlocProvider`/`RepositoryProvider`, composition root unique (`lib/injection.dart` ou `main.dart`) |
| URLs en dur | `--dart-define=API_URL=...` (F13) |
| 51 fichiers dart, ~11 tests widget | Feature-first `domain/data/presentation` ; `bloc_test` par bloc ; tests existants adaptés |

### Conservé tel quel (zéro refonte visuelle)

`core/theme/app_theme.dart`, `core/i18n/i18n.dart` + `assets/i18n/fr.json`, tous les écrans `features/*`, widgets `PressScale`/`Stagger`/`EmptyState`/`KimchiMark`, assets photos, structure 430 px shell + dock 5 onglets.

## 2 Facultés — structure cible

```
<new-repo>/
  api/                      # Node.js + Express + MongoDB
    src/
      config/               # env validé au boot (zod)
      lib/                  # db (mongoose), errors, http helpers
      modules/
        auth/               # routes, controller, service, model User/Session, dto
        restaurants/        # + menu categories/items (sous-ressource ou module menu)
        orders/             # orders + order_items + transitions de statut
        zones/              # zones de livraison (catalogue statique ou collection)
        favorites/          # favoris client
        admin/              # stats/overview simple (optionnel M3)
      middleware/           # auth (access token), authorize(roles), validate(zod), errorHandler, rateLimit
      seed.ts
    test/                   # integration: auth, chaque ressource, authz (user B != user A)
    .env.example
  app/                      # Flutter (copie de client/ribo-client du repo Ribo, renomme Kimchi)
    lib/
      main.dart             # composition root
      injection.dart        # get_it
      core/                 # theme, i18n, errors/failures, network (dio client), storage
      features/
        auth/               # domain: entities, repo contract ; data: remote+local, models ; presentation: bloc, pages
        home|catalog/       # découverte (ex-home + search)
        restaurant/         # détail resto + menu
        cart/               # panier (Cubit)
        checkout/           # adresse, paiement (COD), confirmation
        orders/             # liste + détail + suivi checkpoints
        favorites/
        account/            # profil, adresses, déconnexion ; espace restaurant (commandes à traiter)
      app/                  # router (go_router), shell
    test/                   # bloc_test + tests widget adaptés
  docs/                     # design.pdf, report.pdf, slides.pdf, screenshots/, api.http|openapi
  .github/workflows/ci.yml  # api: tsc + tests ; app: analyze + test + format check
  README.md
```

## 3 API — spec fonctionnelle (squelette du design.pdf)

### Collections MongoDB

| Collection | Champs clés | Index |
|---|---|---|
| `users` | `email` (unique, lowercase), `passwordHash` (argon2id), `role` ∈ `customer\|restaurant\|admin`, `name`, `phone?`, `restaurantId?` (si rôle restaurant), `createdAt` | `email` unique, `role` |
| `sessions` | `userId`, `refreshTokenHash`, `expiresAt`, `revokedAt?`, `replacedBy?` | `userId`, `refreshTokenHash` unique, TTL `expiresAt` |
| `restaurants` | `name`, `zoneId`, `address`, `phone`, `photos[]`, `openHourMinutes`, `closeHourMinutes`, `minOrderXof`, `prepTimeMin`, `acceptingOrders`, `ratingAvg?` | `zoneId`, geospatial optionnel (`2dsphere` si coords), `acceptingOrders` |
| `menuCategories` | `restaurantId`, `name`, `sortOrder` | `restaurantId` |
| `menuItems` | `restaurantId`, `categoryId`, `name`, `description?`, `priceXof` (int), `available`, `photo?` | `restaurantId`, `categoryId`, texte `name` (recherche) |
| `orders` | `orderNumber`, `customerId`, `restaurantId`, `items[]` (embed `{itemId,name,qty,unitPriceXof,note?}`), `status`, `fulfillmentMode` ∈ `delivery\|pickup`, `address?`, `subtotalXof`, `deliveryFeeXof`, `totalXof`, `paymentMethod` ∈ `cash\|mobile_money` (simulation honnête), `placedAt`, `statusHistory[]` `{status,at,by}` | `customerId`, `restaurantId`, `status`, `placedAt` |
| `zones` | `id`, `name`, `centerLat`, `centerLng`, `radiusKm` | `id` unique |
| `favorites` | `userId`, `restaurantId` / `itemId` | compound unique `(userId, restaurantId)` |

Règle embed-vs-reference à justifier dans design.pdf : `orderItems` **embarqués** dans `orders` (snapshot prix/nom — le menu peut changer après commande) ; `menuCategories/menuItems` **référencés** (vivent leur vie propre).

### Statuts commande (state machine pure, testée unitairement)

`placed → accepted → preparing → ready → picked_up → delivered` (+ `cancelled` avant `accepted` seulement, avec raison). Transitions autorisées par rôle : client annule tant que `placed` ; restaurant accepte/prépare/ready ; admin peut tout. Aucun saut d'état.

### Endpoints (extrait — table complète dans README + `docs/api.http`)

| Méthode | Path | Rôle | Succès | Erreurs principales |
|---|---|---|---|---|
| POST | `/auth/register` | public | 201 | 409 email pris, 422 validation |
| POST | `/auth/login` | public | 200 (tokens) | 401 credentials, 429 rate-limit |
| POST | `/auth/refresh` | refresh token | 200 (rotation) | 401 token révoqué/expiré |
| POST | `/auth/logout` | user | 204 | — |
| GET | `/restaurants?zoneId&page&limit&q` | public | 200 paginé | 422 |
| GET | `/restaurants/:id` (menu inclus) | public | 200 | 404 |
| GET/POST/DELETE | `/favorites` | customer | 200/201/204 | 401, 404 |
| POST | `/orders` | customer | 201 | 422 (items indisponibles, zone non couverte, min order), 409 resto fermé |
| GET | `/orders` / `/orders/:id` | customer (les siens), restaurant (les siens), admin (tous) | 200 | 403/404 |
| PATCH | `/orders/:id/status` | restaurant (son resto), admin | 200 | 409 transition invalide |
| GET | `/admin/overview` | admin | 200 | 403 |

### Exigences sécurité → implémentation

- **A3** `src/config/env.ts` : zod parse au boot, crash si invalide ; `.env.example` sans valeurs réelles.
- **A4** middleware `validate(schema)` zod `.strict()` sur body/query/params — unknown fields droppés.
- **A5** `errorHandler` unique : `{ error: { code, message, details? } }`.
- **A6** `argon2` (hash), access JWT 15 min, refresh 30 j **hashé SHA-256 en `sessions`**, rotation + détection de réutilisation → révocation chaîne.
- **A7** middleware `requireRole(...)` + filtres dans les services (`customerId = req.user.id` injecté, jamais depuis le body).
- **A9** pagination `?page&limit` (limit ≤ 50) + `q` sur restaurants/menuItems (regex insensible à la casse ou index texte).
- **A10** indexes listés ci-dessus.
- **A11** helmet, `express-rate-limit` sur `/auth/*` (ex. 20 req/15 min), `express.json({ limit: '100kb' })`.
- **A12** tests Supertest : inscription→login→refresh→logout ; CRUD restaurant ; commande complète ; **authz** : customer B GET `/orders/:id` de A → 404/403 ; restaurant X ne touche pas les commandes de Y ; admin only.
- **A13** README endpoint table + `docs/api.http` (ou OpenAPI yaml).
- **A14** MongoDB Atlas (IP whitelist `0.0.0.0/0` pour Render/Railway) + hébergement → URL HTTPS dans `API_URL`.

## 4 App — refonte interne détaillée

### Correspondance state → BLoC

| État actuel (`AppState`) | Bloc/Cubit cible | Notes |
|---|---|---|
| `onboarded`, `zoneId`, `shellTab` | `SessionCubit` / prefs simples | onboarding = flag local, pas un bloc |
| `accountPhone/Name`, `signIn/signOut` | `AuthBloc` | états `unauthenticated/authenticating/authenticated/failure` ; guard go_router sur cet état |
| catalogue, recherche, catégories | `CatalogBloc` (home) + `SearchBloc` avec **`debounce`** sur `SearchChanged` | transformer délibéré F8 |
| détail resto + menu | `RestaurantBloc` | |
| panier (`addLine`, quantités, notes) | `CartCubit` | **optimistic + rollback** : muter le state, persister async, rollback sur erreur serveur au checkout |
| `placeOrder` + checkpoints | `CheckoutBloc` puis `OrderTrackingBloc` | statuts réels depuis `GET /orders/:id` (polling 10 s au MVP) |
| `orders`, `orderById` | `OrdersBloc` | |
| `favorites` | `FavoritesBloc` | optimistic toggle + rollback (F8) |
| `savedAddresses` | `AccountBloc` ou datasource local | |

### Exigences F1–F14 → application

- **F1** `lib/features/<f>/{domain,data,presentation}` ; `domain` n'importe ni Flutter ni Dio (entities pures + contrats repository).
- **F2** `flutter_bloc` ; Cubit pour panier/favoris si plus simple — justifier en soutenance.
- **F3** `Result<T,Failure>` (sealed `Failure` : `NetworkFailure`, `ServerFailure(422 details)`, `AuthFailure`, `CacheFailure`) mappé **une fois** dans la data source.
- **F4** `get_it`: `AuthRepository`, `CatalogRepository`, `OrderRepository`, datasources, `AuthBloc`, etc. — un seul `configureDependencies()`.
- **F5** `go_router` : `/onboarding`, `/shell` (5 tabs), `/restaurants/:id`, `/items/:id`, `/cart`, `/checkout`, `/orders/:id`, `/account`, `/restaurant-space` ; `redirect` → `/login` si `!authenticated` sur routes protégées.
- **F6** `flutter_secure_storage` (access+refresh) ; **interceptor Dio** : sur 401 → refresh une fois (queue `Completer` pour appels concurrents) → retry ; refresh failed → `AuthBloc.add(LoggedOut)`.
- **F7** chaque écran data : `loading / empty / error(retry) / content` — `EmptyState` existant réutilisé.
- **F8** optimistic favorites + cart persistence ; `debounce` search.
- **F9** cache-then-network : restaurants list → SQLite/JSON cache (shared_preferences ou `drift` lite) affiché instantanément, refresh background.
- **F10** formulaires (checkout adresse/tél, auth register/login) : validation client + mapping 422 → erreurs par champ.
- **F11** `bloc_test` : succès + échec pour chaque bloc ; tests existants (11 fichiers) adaptés aux nouveaux états.
- **F12** `flutter analyze` clean, `dart format`, lints stricts.
- **F13** `const apiUrl = String.fromEnvironment('API_URL')` — jamais en dur.
- **F14** `flutter build apk --release` sur téléphone réel ; tag `v1.0.0`.

### Espace restaurant (rôle)

Même app, après login rôle `restaurant` : onglet/espace « Cuisine » — file de commandes `placed`, actions accepter → preparing → ready → picked_up, vue détail commande. Réutilise les écrans existants au maximum (nouvelles pages minimales). Admin : vue overview simple (compteurs) — peut être réduit à une page stats si le temps manque.

## 5 Feature avancée — i18n FR/EN

- `assets/i18n/fr.json` existant = source ; créer `en.json` (mêmes clés, traduction).
- `I18n` : locale persistée (`shared_preferences`), switch runtime dans Account ; `MaterialApp.locale` + `Localizations` ; dates via `intl` (`DateFormat.yMMMd(locale)`), nombres/XOF via `NumberFormat` (espace fine insécable FR / virgule EN selon locale).
- Vérifier : **toutes** les chaînes UI via `t()` — grep guard `TODO(i18n)` sur textes en dur.
- Bonus possible : +2 pts par feature avancée supplémentaire — SSE pour le suivi commande temps réel est le candidat n°2 si le temps le permet (endpoint `GET /orders/:id/events` SSE + `StreamController` dans le bloc).

## 6 Jalons (calendrier book)

- **M0** — repo créé, structure `api/ app/ docs/ .github/`, README squelette, sujet « own topic » soumis (proposition 1 page : contexte Kimchi, acteurs customer/restaurant/admin, ressources, features, règles serveur, advanced = i18n), board issues créé, instructor invité.
- **M1** — `docs/design.pdf` 6–10 p. : réutiliser `docs/prd.md` + `stories.md` + `architecture.md` de Kimchi → user stories (10–20, must/should/could), data model Mongo (ci-dessus), table endpoints, wireframes (screenshots de l'UI existante), diagrammes archi + couches app, plan d'équipe/risques.
- **M2 walking skeleton** — register/login/refresh/logout + `GET /restaurants` + liste affichée dans l'app (cache-then-network) + guard go_router + CI verte + API déployée HTTPS. **C'est le jalon critique** : auth token + dio refresh interceptor.
- **M3 feature complete** — catalogue → panier → commande → suivi ; espace restaurant ; authz tests par ressource ; pagination + recherche débouncée ; optimistic updates ; bloc_tests ; `flutter analyze` clean.
- **M4 release** — i18n EN, polish, APK release sur téléphone, `docs/report.pdf` (10–15 p.), `slides.pdf`, vidéo 3 min, seed script, tag `v1.0.0`, check secrets (`git log -p`, gitleaks), freeze.

## 7 Livrables docs (rappel book §5)

- `docs/design.pdf` (M1) — depuis ce plan + docs Kimchi existants.
- `README.md` — pitch 2 phrases, membres/rôles, liens (API déployée, APK, vidéo), run local <10 min, table endpoints, comptes de test par rôle, limitations.
- `docs/report.pdf` (M4) — 8 sections du book : produit, archi API+app (quoi garder de Kimchi et pourquoi), sécurité (table OWASP API→défenses), 2 blocs expliqués, tests, feature avancée, 3 décisions refaites, contributions individuelles.
- `docs/api.http` ou `openapi.yaml` + table endpoints.
- Tag `v1.0.0` + APK attaché + API seedée + vidéo.

## 8 Risques & mitigations

| Risque | Mitigation |
|---|---|
| Refactor Provider→BLoC sous-estimé (AppState monolithique ~1000+ lignes ?) | M2 squelettes d'abord sur 1 feature ; migrer feature par feature, jamais big-bang |
| Refresh token concurrent (3×401 simultanés — question jury classique !) | Interceptor avec file `Completer` : un seul refresh à la fois, les autres attendent ; test dédié |
| Portée "restaurant + admin" dans la même app | Livrer client d'abord (M3), espace resto = pages minimales ; admin = 1 page stats |
| Déploiement Atlas + hosting | M2 : déployer tôt (book §9), whitelist IP, `.env` prod |
| "Code you cannot explain" (package deps, interceptors) | Chaque pattern documenté dans report.pdf §4 ; tests qui prouvent le comportement |
| i18n : chaînes en dur oubliées | grep guard + revue manuelle des écrants reportés |
| Mongo vs habitudes SQL (transactions, jointures) | `orderItems` embed règle les jointures ; transactions multi-doc pour POST /orders (stock/eventuels) |

## 9 Réutilisation Kimchi — inventaire

**Réutilisable directement** : UI Flutter complète (thème, écrans, widgets, i18n FR, assets), concepts domaine (zones, menus, commandes, checkpoints honnêtes FR-08), données seed (restaurants/dishes), format XOF, stories/PRD/architecture comme base du design.pdf.

**Réutilisable comme spec, pas comme code** : schéma DB (→ Mongoose), règles métier pures (→ services testés), endpoints web (→ REST API).

**Non réutilisable** : Next.js/Drizzle/Postgres/Better Auth (stack imposée différente), ledger settlements (hors scope), OTP phone (→ email+mdp), Flutter Provider/mock (→ BLoC/API réelle).

## 10 Prochaine étape

Créer le repo → `npm create` structure `api/` (Express+TS+Mongoose hello-world avec /health) et `app/` (copie de `client/ribo-client`), push initial, inviter instructor, soumettre le sujet M0. Ensuite M1 : rédaction `design.pdf`.
