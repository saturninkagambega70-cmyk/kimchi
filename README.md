# Kimchi

Application de livraison de repas — projet de classe **Advanced Mobile Development**
(Flutter + BLoC · Node.js + Express + MongoDB · Clean Architecture).

Ex-produit **Ribo**, adapté au project book : même UI, même nom de domaine
(marketplace client / restaurant / admin), stack imposée par le cours.

## Structure

```
api/    API REST — Node 24, Express 5, Mongoose, TypeScript strict, Zod
app/    App mobile — Flutter, flutter_bloc, go_router, get_it, dio
docs/   design.md, api.http, report.pdf, slides.pdf, plans
```

## Démarrage rapide

```bash
# API (port 4000)
cd api && cp .env.example .env   # remplir MONGO_URI + secrets JWT (48+ chars)
npm install && npm run dev

# App (port — émulateur/appareil)
cd app && flutter pub get && flutter run \
  --dart-define=API_URL=http://localhost:4000
```

Requêtes prêtes à l'emploi : [`docs/api.http`](docs/api.http) (REST Client /
JetBrains HTTP Client). Healthcheck : `GET /health` à la racine.

**Déploiement** : API live sur Render — `https://kimchi-api-5jn7.onrender.com`
(healthcheck `GET /health`, plan free avec cold start ~30-60 s).
MongoDB Atlas en base. Voir [`docs/deploy.md`](docs/deploy.md) pour la
procédure (blueprint `render.yaml` à la racine, image Docker
`api/Dockerfile` en alternative).

## API — table des endpoints

Base `/api/v1`. Format d'erreur unique :
`{ "error": { "code", "message", "details?" } }`.
Succès liste : `{ "data": [...], "meta": { "page", "limit", "total" } }`.
Ids Mongo validés (`ObjectId`), corps/query/params validés par Zod `.strict()`
(422 en cas d'erreur). Montants **XOF entiers**. `Bearer` = access token JWT 15 min.

| Méthode | Path | Rôle | Succès | Erreurs principales |
|---|---|---|---|---|
| GET | `/health` *(racine)* | public | 200 statut/service/db | — |
| POST | `/auth/register` | public | 201 `{user, tokens}` | 409 email, 422 |
| POST | `/auth/login` | public | 200 `{user, tokens}` | 401, 422 |
| POST | `/auth/refresh` | refresh token (body) | 200 `{tokens}` rotatif | 401 révoqué/réutilisé, 422 |
| POST | `/auth/logout` | refresh token (body) | 204 | 401, 422 |
| POST | `/auth/claim` | Bearer, `{guestTokens:[...]}` | 200 commandes invitées rattachées au compte | 401, 422 |
| GET | `/zones` | public | 200 `{data}` | — |
| GET | `/restaurants?zoneId&q&page&limit` | public | 200 paginé + `openNow` | 422 |
| GET | `/restaurants/:id` | public | 200 fiche + `menu{categories,items}` | 404, 422 |
| PATCH | `/restaurants/:id` | restaurant (le sien), admin | 200 restaurant | 403 rôle, 404 autre resto, 422 |
| GET | `/restaurants/:id/menu/categories` | restaurant (le sien), admin | 200 catégories (même inactives) | 404, 422 |
| POST | `/restaurants/:id/menu/categories` | restaurant (le sien), admin | 201 catégorie | 404, 422 |
| PATCH | `/restaurants/:id/menu/categories/:categoryId` | restaurant (le sien), admin | 200 catégorie | 404, 422 |
| DELETE | `/restaurants/:id/menu/categories/:categoryId?permanent=true` | restaurant (le sien), admin | 200 désactivation (défaut) ; suppression si vide et `permanent=true` | 409 catégorie non vide, 404, 422 |
| GET | `/restaurants/:id/menu/items?categoryId` | restaurant (le sien), admin | 200 plats (même indisponibles) | 404, 422 |
| POST | `/restaurants/:id/menu/items` | restaurant (le sien), admin | 201 plat (`priceXof` entier) | 404 catégorie étrangère/inactive, 422 |
| PATCH | `/restaurants/:id/menu/items/:itemId` | restaurant (le sien), admin | 200 plat | 404 plat/catégorie étrangers, 422 |
| DELETE | `/restaurants/:id/menu/items/:itemId?permanent=true` | restaurant (le sien), admin | 200 `available=false` (défaut) ; suppression si `permanent=true` | 404, 422 |
| GET | `/favorites` | customer | 200 `{data}` | 401 |
| POST | `/favorites` | customer | 201 favori (restaurant **ou** item) | 401, 422 |
| DELETE | `/favorites/:type/:id` | customer | 204 (`type` = `restaurant` \| `item`) | 401, 404, 422 |
| GET | `/addresses` | customer | 200 `{data}` | 401 |
| POST | `/addresses` | customer | 201 adresse | 401, 422 |
| DELETE | `/addresses/:id` | customer | 204 | 401, 404, 422 |
| POST | `/orders` | customer (compte, Bearer JWT) | 201 commande (prix recalculés serveur) | 401, 409 resto fermé, 422 (items/zone/min) |
| POST | `/orders/guest` | public (invité, `contactName` + `contactPhone` obligatoires) | 201 commande + jeton opaque `X-Guest-Token` (hashé côté serveur) | 409 resto fermé, 422 (contact/items/zone/min) |
| GET | `/orders/guest/:id` | public, en-tête `X-Guest-Token` | 200 commande + checkpoints réels | 401/404 jeton invalide/étranger, 422 |
| POST | `/orders/guest/:id/cancel` | public, en-tête `X-Guest-Token` | 200 commande annulée | 401/404 jeton invalide/étranger, 409 trop tard, 422 |
| GET | `/orders?page&limit&restaurantId` | customer (siennes) / restaurant (siennes) / admin (toutes) | 200 paginé | 401, 422 |
| GET | `/orders/:id` | idem, scopé | 200 commande | 401, 404 (anti-fuite), 422 |
| PATCH | `/orders/:id/status` | restaurant (son resto), admin | 200 commande | 401, 403 rôle, 404, 409 transition invalide, 422 |
| POST | `/orders/:id/cancel` | customer (auteur, `placed`) | 200 commande | 401, 404, 409 trop tard, 422 |
| POST | `/orders/:id/rating` | customer (auteur, `delivered`) | 201 note | 401, 404, 409 déjà noté, 422 |
| GET | `/admin/overview` | admin | 200 compteurs + CA livré | 401, 403 |
| PATCH | `/admin/restaurants/:id` | admin | 200 restaurant | 401, 403, 404, 422 |

Règles d'autorisation : un client ne voit que ses commandes/adresses/favoris
(404 pour une ressource d'autrui, pas 403) ; un restaurateur ne modifie que SON
restaurant et SON menu (404 sinon) ; l'admin conserve tous les droits. Les
transitions de commande passent toujours par la machine à états pure
`canTransition()` (`placed → accepted → preparing → ready → picked_up → delivered`,
`cancelled` depuis `placed`/`accepted` selon l'acteur).

## Comptes de test (démo M4)

API déployée : `https://kimchi-api-5jn7.onrender.com`. Ces comptes sont créés
par `npm run seed` (upsert idempotent) et présents sur la base déployée :

| Rôle | Email | Mot de passe | Usage dans la démo |
|---|---|---|---|
| `customer` | `client@kimchi.bf` | `Client1234!` | parcours client : catalogue → panier → commande → suivi |
| `restaurant` | `chezawa@kimchi.bf` | `Resto1234!` | file des commandes de Chez Awa, transitions de statut |
| `admin` | `admin@kimchi.bf` | `Admin1234!` | vue d'ensemble, gestion des restaurants |

Un visiteur peut parcourir le catalogue et les menus **publiquement**, puis
choisir entre deux parcours également valides :

1. **Compte d'abord** — créer son compte (`POST /auth/register`, ou l'un des
   comptes de test ci-dessus), puis commander avec `POST /orders` (Bearer JWT).
2. **Commande invitée d'abord** — `POST /orders/guest` est public et exige
   `contactName` + `contactPhone` ; la réponse fournit un jeton opaque
   `X-Guest-Token` (hashé côté serveur) qui permet de suivre
   (`GET /orders/guest/:id`) et d'annuler (`POST /orders/guest/:id/cancel`) la
   commande. En créant un compte ensuite, `POST /auth/claim` (Bearer +
   `{guestTokens:[...]}`) rattache ces commandes invitées au compte.

Le compte reste nécessaire pour les favoris, les adresses, les notations et
pour retrouver tout l'historique après récupération. Aucun faux statut, aucun
faux GPS ; les prix sont toujours recalculés côté serveur depuis `menuItems`.
Les inscriptions clientes libres restent possibles via `POST /auth/register`.

## Tests

```bash
cd api
npm run typecheck     # 0 erreur TS (strict + exactOptionalPropertyTypes)
npm test              # vitest : unitaires + intégration MongoDB en mémoire
```

Les tests DB démarrent **une instance `mongodb-memory-server` isolée** (port
aléatoire, `dbPath` temporaire, base `kimchi_test`) via `test/global-setup.ts` ;
les collections sont vidées entre les tests. Aucun service Mongo local n'est
nécessaire.

Le binaire `mongod` fourni par `mongodb-memory-server` est lié à OpenSSL 3.
Sur Fedora 45 (OpenSSL 4 uniquement), le script `pretest`
`api/scripts/ensure-mongo-libs.mjs` récupère sans root le paquet de
compatibilité et l'extrait dans `api/node_modules/.cache/kimchi-openssl3` :

```bash
npm approve-scripts mongodb-memory-server   # npm ≥ 11 : npm install-scripts approve mongodb-memory-server
npm run setup:mongo-libs                     # idempotent, forcé aussi par npm test
```

Sur un système sans `dnf`, installer `libssl3` (Debian/Ubuntu) ou définir
`KIMCHI_MONGO_LIB_DIR` vers un dossier contenant `libcrypto.so.3` et
`libssl.so.3`.

## État

- [x] `app/` : UI Kimchi complète (ex-Ribo), `flutter analyze` clean
- [x] `api/` : auth (register/login/refresh rotatif/logout), catalog, menu CRUD
      restaurant, orders + machine à états, favoris, adresses, admin
- [x] `api/` : typecheck clean, tests unitaires + intégration DB verts
- [x] `docs/api.http` + table des endpoints ci-dessus
- [x] `docs/design.pdf` (8 pages, généré depuis `docs/design.md`) — jalon M1
- [x] `docs/report.pdf` (brouillon 5 pages, `docs/report.md`) — jalon M4
- [x] Comptes de test des 3 rôles sur l'API déployée (issue #10)
- [x] i18n EN : `assets/i18n/en.json` complet, switch FR/EN persistant dans
      **Profil → Langue**, dates/montants/distance localisés via `intl`
- [x] APK release : `app/build/app/outputs/flutter-apk/app-release.apk`
      (`flutter build apk --release --dart-define=API_URL=https://kimchi-api-5jn7.onrender.com`)
      — signature v2 vérifiée, `versionName 1.0.0`
- [ ] Installation + démo sur un téléphone réel (issue #11) : nécessite un
      appareil Android connecté (API déployée, elle, opérationnelle)
- [x] Déploiement API : `https://kimchi-api-5jn7.onrender.com` (Render + Atlas,
      seedée) — `flutter run --dart-define=API_URL=https://kimchi-api-5jn7.onrender.com`
- [ ] Features app restantes (M3) + `report.pdf`/`slides.pdf`/vidéo (M4)

Voir `AGENTS.md` (règles + état), `docs/design.md` (design M1),
`docs/plan-migration.md` §6 (reste à faire exhaustif).
