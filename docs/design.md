# Kimchi — Document de design (M1)

> Projet de classe « Advanced Mobile Development » — version markdown de
> `docs/design.pdf` (6–10 pages). Source de vérité fonctionnelle : ce fichier.
> Produit issu de Ribo (marketplace de livraison de repas, Ouagadougou).

## 1. Produit

### Problème

Commander un repas à Ouagadougou repose sur WhatsApp/telefonies informelles :
pas de catalogue fiable, pas de suivi de commande, pas de traçabilité des
paiements. Kimchi est une marketplace qui met en relation clients, restaurants
et livreurs avec un suivi honnête de la commande (checkpoint states — jamais
de faux statut, jamais de fausse position GPS).

### Acteurs

| Rôle | Description |
|---|---|
| `customer` | Parcourt le catalogue et les menus **publiquement**. Deux parcours de commande sont valides : avec un compte (`POST /orders`, Bearer JWT) **ou** en invité (`POST /orders/guest`, public, `contactName` + `contactPhone` obligatoires, jeton opaque `X-Guest-Token` pour suivre et annuler). Le compte permet ensuite de récupérer les commandes invitées (`POST /auth/claim`), d'enregistrer favoris et adresses, de noter et de retrouver tout l'historique. |
| `restaurant` | Gère son menu (catalogue lu publiquement ; écriture admin/service), reçoit et traite les commandes (accepter → préparer → prête → récupérée). |
| `admin` | Vue d'ensemble (compteurs), peut modifier tout statut de commande, gestion des restaurants. |

### User stories (priorisées)

**Must**

1. En tant qu'invité, je veux choisir une zone et voir les restaurants ouverts dans ma zone, avec la possibilité de commander en invité puis de récupérer ma commande en créant un compte.
1 bis. En tant qu'invité, je veux récupérer mes commandes invitées en créant un compte (`POST /auth/claim`), pour retrouver leur historique dans mon compte.
2. En tant qu'invité, je veux rechercher un plat ou un restaurant par nom, pour trouver vite.
3. En tant que client, je veux voir le menu d'un restaurant par catégories, pour choisir mes plats.
4. En tant que client, je veux ajouter des plats au panier avec quantités et notes, pour composer ma commande.
5. En tant que client, je veux passer commande (livraison ou retrait) avec adresse et mode de paiement (espèces / mobile money simulé), pour être livré.
6. En tant que client, je veux suivre ma commande par checkpoints horodatés (reçue → acceptée → en préparation → prête → récupérée → livrée), pour savoir où en est ma commande.
7. En tant qu'utilisateur authentifié, je veux annuler ma commande tant qu'elle n'est pas acceptée, pour me rétracter.
8. En tant que restaurant, je veux voir les nouvelles commandes de mon restaurant et les faire avancer, pour préparer les repas.
9. En tant qu'utilisateur, je veux m'inscrire / me connecter (email + mot de passe) avec session persistante et renouvellement automatique, pour sécuriser mon compte.
10. En tant qu'utilisateur, je veux gérer mes adresses et mon profil, pour commander plus vite.
11. En tant qu'utilisateur, je veux ajouter des restaurants/plats en favoris, pour les retrouver.
12. En tant qu'admin, je veux une vue d'ensemble des commandes et restaurants, pour superviser la plateforme.

**Should**

13. En tant qu'utilisateur, je veux une interface FR/EN commutable, pour utiliser l'app dans ma langue.
14. En tant que client, je veux noter un restaurant après livraison, pour aider les autres.
15. En tant que restaurant, je veux marquer mon restaurant ouvert/fermé, pour arrêter les commandes hors horaires.

**Could**

16. En tant que client, je veux recevoir une notification quand ma commande est prête.
17. En tant qu'utilisateur, je veux voir les restaurants sur une carte avec distance.

## 2. Modèle de données (MongoDB / Mongoose)

### Collections

| Collection | Champs principaux | Index |
|---|---|---|
| `users` | `email` (unique, lowercase), `passwordHash` (argon2id), `name`, `phone?`, `role` ∈ `customer\|restaurant\|admin`, `restaurantId?`, `createdAt` | `email` unique, `role` |
| `sessions` | `userId`, `refreshTokenHash` (sha256), `expiresAt`, `revokedAt?`, `replacedBy?` | `refreshTokenHash` unique, `userId`, TTL `expiresAt` |
| `zones` | `id`, `name`, `centerLat`, `centerLng`, `radiusKm`, `active` | `id` unique |
| `restaurants` | `name`, `zoneId`, `address`, `phone?`, `photos[]`, `openHourMinutes`, `closeHourMinutes`, `minOrderXof`, `prepTimeMin`, `acceptingOrders`, `ratingAvg?`, `ratingCount?` | `zoneId`, `acceptingOrders`, texte `name` |
| `menuCategories` | `restaurantId`, `name`, `sortOrder` | `restaurantId`, compound `(restaurantId, sortOrder)` |
| `menuItems` | `restaurantId`, `categoryId`, `name`, `description?`, `priceXof` (int), `available`, `photo?` | `restaurantId`, `categoryId`, texte `name` |
| `orders` | `orderNumber` (unique), `customerId`, `restaurantId`, `items[]` **embed** `{menuItemId, name, qty, unitPriceXof, note?}`, `status`, `fulfillmentMode` ∈ `delivery\|pickup`, `address?`, `contactName?`, `contactPhone?`, `subtotalXof`, `deliveryFeeXof`, `totalXof`, `paymentMethod` ∈ `cash\|mobile_money`, `placedAt`, `statusHistory[]` `{status, at, by}` | `customerId`, `restaurantId`, `status`, `placedAt` |
| `favorites` | `userId`, `restaurantId?`, `menuItemId?` (exactement un des deux) | compound unique `(userId, restaurantId)`, `(userId, menuItemId)` |
| `addresses` | `userId`, `label`, `line`, `zoneId`, `lat?`, `lng?` | `userId` |
| `ratings` | `orderId` (unique), `customerId`, `restaurantId`, `score` 1–5, `comment?` | `orderId` unique, `restaurantId` |

### Décisions embed vs reference

- **`orders.items` embarqué** : snapshot `{name, unitPriceXof}` au moment de la
  commande — le menu évolue, la commande doit rester figée. Le prix total est
  **toujours recalculé côté serveur** depuis les prix courants validés contre
  les `menuItems` (jamais depuis le body client).
- **`menuItems`/`menuCategories` référencés** : cycle de vie propre, édités
  par le restaurant.
- **`sessions` séparé de `users`** : révocation sans toucher au compte ;
  rotation de refresh token = nouvelle session, ancienne marquée `replacedBy`.
- **`statusHistory` embarqué dans `orders`** : append-only, toujours lu avec
  la commande, pas de requête transverse.
- Pas de collection `deliveries`/`couriers` au MVP noté : le mode `delivery`
  est géré par honor checkpoint (`picked_up → delivered`) sans acteur coursier
  dans l'app (documenté comme limitation connue).

## 3. API — table des endpoints

Base `/api/v1`. Format d'erreur unique : `{ "error": { "code", "message", "details?" } }`.
Succès liste : `{ "data": [...], "meta": { "page", "limit", "total" } }`.

| Méthode | Path | Rôle | Succès | Erreurs principales |
|---|---|---|---|---|
| POST | `/auth/register` | public | 201 `{user, tokens}` | 409 email, 422 |
| POST | `/auth/login` | public | 200 `{user, tokens}` | 401, 429 |
| POST | `/auth/refresh` | refresh token (body) | 200 `{tokens}` rotation | 401 révoqué/réutilisé |
| POST | `/auth/logout` | Bearer | 204 | 401 |
| POST | `/auth/claim` | Bearer (compte), `{guestTokens:[...]}` | 200 commandes rattachées au compte | 401, 422 (jetons invalides/format) |
| GET | `/zones` | public | 200 | — |
| GET | `/restaurants?zoneId&page&limit&q` | public | 200 paginé | 422 |
| GET | `/restaurants/:id` | public | 200 + `menu{categories,items}` | 404 |
| PATCH | `/restaurants/:id` | restaurant (le sien), admin | 200 | 403, 404, 422 |
| GET/POST/DELETE | `/favorites` `/favorites/:type/:id` | customer | 200/201/204 | 401, 404 |
| GET/POST/DELETE | `/addresses` | customer | 200/201/204 | 401, 422 |
| POST | `/orders` | customer (compte, Bearer JWT) | 201 commande | 401, 422 (items, zone, min, horaires), 409 resto fermé |
| POST | `/orders/guest` | public (invité, `contactName` + `contactPhone` obligatoires) | 201 commande + jeton opaque `X-Guest-Token` | 422 (contact, items, zone, min, horaires), 409 resto fermé |
| GET | `/orders/guest/:id` | public, en-tête `X-Guest-Token` | 200 commande + checkpoints réels | 401/404 jeton absent, invalide ou étranger, 422 |
| POST | `/orders/guest/:id/cancel` | public, en-tête `X-Guest-Token` | 200 commande annulée | 401/404 jeton absent, invalide ou étranger, 409 trop tard, 422 |
| GET | `/orders` | customer (les siens) / restaurant (les siens) / admin (tous, `?restaurantId`) | 200 paginé | 401 |
| GET | `/orders/:id` | idem, scopé | 200 | 403/404 |
| PATCH | `/orders/:id/status` | restaurant (son resto) / admin | 200 | 409 transition invalide, 403 |
| POST | `/orders/:id/cancel` | customer (auteur, si `placed`) | 200 | 409 trop tard |
| POST | `/orders/:id/rating` | customer (auteur, si `delivered`) | 201 | 409 déjà noté |
| GET | `/admin/overview` | admin | 200 compteurs | 403 |

Les deux parcours sont valides : compte avant la commande, ou commande invitée
puis récupération par `POST /auth/claim`. Le jeton `X-Guest-Token` est opaque,
généré puis **hashé côté serveur** (jamais stocké en clair) et donne accès
uniquement au suivi/annulation de la commande invitée. Dans les deux cas, les
prix sont **toujours recalculés serveur** depuis `menuItems`, jamais acceptés
depuis le body client. Aucun statut ni position GPS ne sont inventés.

### Règles d'autorisation (résumé BR)

- customer : ses commandes, ses favoris, ses adresses, ses avis — jamais ceux d'autrui (404, pas 403, pour ne pas fuiter l'existence).
- restaurant : commandes de **son** `restaurantId` uniquement ; ne lit pas les clients d'autres restos.
- admin : tout lire ; transitions de statut toutes autorisées.
- transitions : `placed→accepted→preparing→ready→picked_up→delivered`, `cancelled` uniquement depuis `placed` (client) ou `accepted` (restaurant, avec motif). Machine à états pure `order-state.ts`, testée exhaustivement.

### Sécurité

- Argon2id (`argon2`), JWT access 15 min (secret dédié), refresh 30 j **hashé
  SHA-256** en `sessions`, rotation à chaque `/auth/refresh`, réutilisation
  d'un token révoqué → révocation de toute la chaîne.
- `helmet`, rate-limit strict sur `/auth/*` (20/15 min), body limit 100 ko.
- Zod `.strict()` sur tout body/query/params ; IDs Mongo validés `ObjectId`.
- Pagination `limit ≤ 50` ; index sur les champs filtrés.

## 4. App — écrans, navigation, blocs

### Navigation (`go_router`)

```
/onboarding                (public, flag local)
/login  /register          (public)
/shell (StatefulShellRoute, 5 onglets)
  ├─ /home                 CatalogBloc — zones, restaurants, catégories
  ├─ /search               SearchBloc (debounce 300 ms)
  ├─ /orders               OrdersBloc
  ├─ /favorites            FavoritesBloc
  └─ /account              AccountBloc
/checkout/guest|auth       CheckoutBloc — tunnel adresse→contact→paiement→confirm
                           (`guest` = commande invitée, sans compte, avec
                           jeton de commande `X-Guest-Token` ; `auth` = Bearer)
/restaurants/:id           RestaurantBloc (menu par catégories)
/items/:id                 détail plat → ajout panier
/cart                      CartCubit (persisté, optimistic)
/orders/:id                OrderDetailBloc (polling 10 s)
/restaurant-space          cuisine : file commandes du resto (rôle restaurant)
/admin                     vue overview (rôle admin)
```

`redirect` global : `/account`, `/checkout/auth`, `/favorites`,
`/restaurant-space`, `/admin` exigent `AuthState.authenticated` ; `/checkout/guest`
reste public (commande invitée avec `X-Guest-Token`). `/orders` est l'historique
du compte : un invité y voit l'invitation à se connecter, mais suit ses
commandes invitées via le jeton remis au checkout (`/orders/:id` avec
`extra.guestToken`, jamais dans l'URL). Invité → `/login?next=…` pour les routes
réservées au compte.

### Blocs (presentation)

| Bloc | Events clés | States | Transformer |
|---|---|---|---|
| `AuthBloc` | `AuthStarted`, `Registered`, `LoggedIn`, `LoggedOut`, `SessionRefreshed` | `unknown/authenticating/guest/authenticated/failure` | — |
| `CatalogBloc` | `ZoneSelected`, `CatalogRequested` | `loading/content/empty/error` + cache-first | — |
| `SearchBloc` | `SearchChanged(q)` | `idle/loading/results/empty/error` | **`debounce(300ms)`** |
| `RestaurantBloc` | `RestaurantOpened(id)`, `MenuCategorySelected` | `loading/content/error` | — |
| `CartCubit` | `LineAdded/QtyChanged/NoteChanged/Cleared` | `CartState(lines, restaurantId)` persisté | optimistic persist |
| `CheckoutBloc` | `AddressSubmitted`, `OrderPlaced` | `editing/placing/placed/failure(422 field errors)` | — |
| `OrdersBloc` | `OrdersRequested`, `OrderCancelled` | `loading/content/empty/error` | — |
| `OrderDetailBloc` | `OrderOpened`, `TrackingTick` | `loading/content/error` + statut | polling `Timer.periodic` 10 s |
| `FavoritesBloc` | `FavoriteToggled` | `loading/content` | **optimistic + rollback** |
| `AccountBloc` | `ProfileUpdated`, `AddressAdded/Removed`, `SignedOut` | `loading/content/error` | — |

### Wireframes

L'UI existe déjà (ex-Ribo) : shell 430 px, dock 5 onglets, header zone,
cartes restaurants, fiche resto à onglets menu, tunnel checkout 3 étapes +
confirmation, timeline commande à checkpoints. Les wireframes = screenshots
de l'app actuelle (`docs/screenshots/`, à produire à M4). Aucun changement
visuel n'est introduit par la migration — seules la source de données et la
gestion d'état changent.

## 5. Architecture

### Système

```
┌────────────┐   HTTPS/JSON    ┌─────────────────────────────┐
│ Kimchi App │ ──────────────► │ kimchi-api (Express)        │
│ Flutter    │  Bearer JWT     │  routes → controllers →     │
│ BLoC/Repo  │                 │  services → models (Mongoose)│
└─────┬──────┘                 └──────────┬──────────────────┘
      │ secure storage (tokens)           │ MONGO_URI
      │ shared_preferences (cache)        ▼
      │                            ┌─────────────┐
      └── fallback demo (mock)     │ MongoDB     │
           si API_URL vide         │ (Atlas/prod │
                                   │  local/dev) │
                                   └─────────────┘
```

### Couches app — feature `orders` (exemple)

```
presentation/   OrderDetailScreen ── BlocBuilder<OrderDetailBloc>
                  ▲ events: OrderOpened, TrackingTick
                OrderDetailBloc ── états: loading/content/error
                  │ appelle
domain/         OrderRepository (contrat) ── Result<Order, Failure>
                  ▲ implémenté par
data/          OrderRemoteDataSource (Dio → GET /orders/:id)
                OrderLocalDataSource (cache JSON)
                OrderModel (DTO JSON ↔ entity Order)
```

Règle : `domain/` n'importe ni Flutter ni Dio ; `presentation/` ne connaît que
des contrats ; le mapping `Failure` se fait une seule fois dans `data/`.

## 6. Plan & risques

- **Équipe** : projet initialement solo — chaque membre doit pouvoir
  expliquer tout le code (règle du book). Si un groupe se forme, répartition
  par feature (auth/catalog vs orders/checkout vs restaurant/admin).
- **Board** : GitHub Projects « Kimchi » — colonnes Todo / In progress /
  Review / Done, une issue par story du §1.
- **Risques** :
  1. Refactor Provider→BLoC sur 15k lignes → migration feature par feature,
     jamais big-bang ; chaque commit laisse `flutter analyze` + tests verts.
  2. Refresh token concurrent → interceptor Dio avec file `Completer`
     (un seul refresh, les autres 401 attendent) + test dédié.
  3. Déploiement Atlas/hosting → M2, whitelist IP, `.env` prod.
  4. « Code you cannot explain » → chaque pattern documenté dans
     `report.pdf` §4 ; tests qui cassent si le code casse.
- **Limitations connues** (honnêteté produit) : paiement mobile money =
  simulation marquée « démo » ; pas de coursier localisé dans le MVP ;
  carte = zones à ancre fixe (pas de GPS live tracking).
