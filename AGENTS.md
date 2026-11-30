# Kimchi — Règles du repo (à lire en premier par tout agent)

Projet de classe **Advanced Mobile Development** : app Flutter (BLoC, Clean
Architecture) + API Node.js/Express/MongoDB. Monorepo :

```
api/   API REST — Node 24+, Express 5, Mongoose, TypeScript strict, Zod
app/   App mobile — Flutter (UI issue de Ribo, renommée Kimchi)
docs/  design.md (design M1), plan-adaptation.md, plan-migration.md
```

## Démarrage

```bash
# API (:4000)
cd api && cp .env.example .env   # remplir MONGO_URI + 2 secrets JWT 48+ chars
npm install && npm run dev      # tsx watch — /health à la racine, API sous /api/v1
npm run typecheck && npm test   # doivent rester verts
npm run seed                    # zones + Chez Awa / Le Baobab + menus

# App
cd app && flutter pub get
flutter run --dart-define=API_URL=http://localhost:4000
flutter analyze && flutter test # analyze DOIT rester clean (CI l'exige)
```

## Stack & conventions API

- **Structure** : `src/modules/<resource>/{*.model.ts, *.dto.ts, *.service.ts, *.routes.ts}` — un module par ressource. `src/middleware/` (validate zod `.strict()`, auth), `src/lib/` (db, errors).
- **Erreurs** : toujours `ApiError`/helpers de `src/lib/errors.ts` → format unique `{ error: { code, message, details? } }`. Routes = `try/catch → next(err)`.
- **Auth** : `requireAuth` (Bearer JWT 15 min) + `requireRole(...)` dans `modules/auth/auth.middleware.ts`. Refresh token = session Mongo, **hashé SHA-256**, rotation à chaque `/auth/refresh`, réutilisation → révocation chaîne. Argon2id pour les mots de passe.
- **Autorisation** : jamais faire confiance au body — `customerId`/`restaurantId` viennent de `req.auth` (JWT). Ressource d'autrui → **404, pas 403** (ne pas fuiter l'existence).
- **Commandes** : machine à états pure `canTransition()` dans `order.model.ts` — tout nouveau statut passe par elle. Prix **toujours recalculés serveur** depuis `menuItems`, jamais depuis le client.
- **Validation** : tout body/query/params via `validate(schema)` (zod `.strict()`). `objectIdSchema` pour les `:id`.
- **Pagination** : `?page&limit` (limit ≤ 50) + `meta { page, limit, total }` sur toute liste.
- **TS strict** : `exactOptionalPropertyTypes` + `noUncheckedIndexedAccess` activés — les `?` et indexations exigent des guards. Express 5 : `req.params.x` peut être `string|string[]|undefined` → `String(req.params.id)`.
- **Secrets** : jamais dans le repo ni l'historique. `.env.example` sans valeurs.

## Stack & conventions App (CRITIQUE : l'UI ne change pas)

- **UI gelée** : thème `KimchiTheme`/`KimchiColors`/`KimchiRadius`/`KimchiShadows`
  (`lib/core/theme/`), i18n **uniquement via `t('cle')`** (catalogue
  `assets/i18n/fr.json` source de vérité, BR-13), widgets `PressScale` /
  `Stagger` / `EmptyState`, shell 430 px + dock 5 onglets. Ne JAMAIS introduire
  de couleur littérale, de chaîne en dur ou de ripple Material.
- **Migration en cours** (cf. `docs/plan-migration.md` §6) : Provider
  `AppState` → BLoC par feature. Aujourd'hui les écrans utilisent
  `context.watch<AppState>()` / `context.read<AppState>()` (58 occurrences,
  23 fichiers) — à remplacer feature par feature, jamais en big-bang.
- **Cible** : `features/<f>/{domain,data,presentation}` ; `domain/` n'importe
  ni Flutter ni Dio ; `Result<T,Failure>` mappé une fois dans `data/` ;
  `get_it` composition root (`injection.dart`) ; `go_router` + guard auth ;
  tokens dans `flutter_secure_storage` ; Dio `--dart-define=API_URL` ;
  refresh token via interceptor avec file `Completer` (anti 3×401
  concurrents — question jury classique).
- **Exigences PDF à couvrir** : loading/empty/error+retry partout (F7),
  optimistic update + rollback (favoris, panier), transformer délibéré
  (`debounce` recherche), cache-then-network (`/restaurants`), validation
  client + erreurs 422 par champ, `bloc_test` par bloc.
- **Argent** : XOF entiers (`formatXof`), jamais de float. **Honnêteté** :
  checkpoints de commande réels uniquement, pas de faux statut/GPS (FR-08).

## Règles produit (non négociables, du project book)

- Argon2id/bcrypt, JWT courts + refresh rotatif hashé — fait côté API.
- ≥3 ressources liées : restaurants → menuItems → orders → favorites/addresses. ✅
- Rôles `customer`/`restaurant`/`admin` avec authz objet + rôle — partiellement fait (API), app à faire.
- Feature avancée livrée : **i18n FR/EN** (`fr.json` source, `en.json` complet,
  switch runtime persistant via `LocaleCubit`, formats `intl` — voir `core/i18n/`).
- Interdits : backend-as-a-service pour les données, state management autre que BLoC/Cubit, code inexplicable.
- **Checkout invité — décision figée (NON NÉGOCIABLE)** : DEUX parcours sont
  valides et documentés à l'identique partout : (a) créer son compte avant de
  commander (`POST /orders`, Bearer JWT) ; (b) commander d'abord en invité
  (`POST /orders/guest`, public, `contactName` + `contactPhone` obligatoires,
  jeton opaque `X-Guest-Token` pour suivre `GET /orders/guest/:id` et annuler
  `POST /orders/guest/:id/cancel`), puis créer un compte et rattacher ces
  commandes avec `POST /auth/claim` (Bearer + `{guestTokens:[...]}`). Le jeton
  invité est opaque et **hashé côté serveur**, jamais stocké en clair. Le
  compte reste nécessaire pour favoris, adresses, notations et pour retrouver
  tout l'historique après récupération ; la navigation publique du catalogue
  et des menus reste ouverte à tous. Jamais de faux compte, jamais de faux
  statut ni de faux GPS ; prix toujours recalculés côté serveur. **Ne pas
  réintroduire de texte disant que l'invité ne peut pas commander** (ni que le
  compte serait obligatoire pour commander). La même vérité doit rester
  identique entre `docs/design.md`, `README.md`, `docs/report.md`, les
  catalogues `app/assets/i18n/fr.json` et `en.json`, et le code.

## Pièges connus

- `mongodb-memory-server` : postinstall bloqué par allow-scripts →
  `npm install-scripts approve mongodb-memory-server` (npm ≥ 11 ; `npm approve-scripts mongodb-memory-server` sur les versions précédentes) avant les tests DB. Sur Fedora 45 (OpenSSL 4), `npm test` prépare automatiquement la compatibilité OpenSSL 3 via `api/scripts/ensure-mongo-libs.mjs` (détails dans README).
- `vitest.config.ts` fournit les env de test — ne pas les supprimer.
- `app/pubspec.yaml` : `name: kimchi_client` (package Dart) mais nom affiché
  `Kimchi`. Renommage déjà fait : plus aucun `ribo` dans `app/`.
- Ancien projet de quiz archivé sur la branche `archive/maquettes-quiz` du remote.
- Repo d'origine du code : `Ribo/` (projet principal) — ce repo en est la copie
  adaptée ; ne pas reporter de modifications locales sans vérifier les deux.

## Livrables restants (jalons)

- **M0** : inviter instructeur, board issues, soumettre sujet « own topic ».
- **M1** : `docs/design.pdf` depuis `docs/design.md` (6–10 p.).
- **M2** : auth end-to-end app↔API + `GET /restaurants` listé + CI verte + API déployée.
- **M3** : toutes les features + authz tests + pagination/recherche + optimistic + bloc_tests.
- **M4** : i18n EN, APK release, `report.pdf`, `slides.pdf`, vidéo 3 min, tag `v1.0.0`.

Le détail exhaustif case-par-case est dans `docs/plan-migration.md` §6.
