# Déploiement de l'API Kimchi (A14 — HTTPS obligatoire)

Cible : API Node.js/Express/Mongoose accessible en HTTPS avec MongoDB Atlas.
Hébergeur de référence : **Render** (plan free, HTTPS automatique) — les
mêmes étapes s'appliquent à Railway/Fly.io (image Docker fournie dans
`api/Dockerfile`).

## 1. MongoDB Atlas (base managée)

1. Créer un compte sur <https://www.mongodb.com/cloud/atlas>.
2. **Create Project** → nom `kimchi`.
3. **Create Cluster** → plan **M0 Sandbox** (gratuit, 512 Mo — suffisant).
4. **Database Access** → *Add New Database User* :
   - méthode *Password*, username ex. `kimchi-api`
   - mot de passe fort → **le noter**
   - rôle : `readWrite` sur la base `kimchi`
5. **Network Access** → *Add IP Address* → `0.0.0.0/0` (Render n'a pas
   d'IP sortante fixe en plan free ; le mot de passe + TLS restent la
   protection. Alternative : restreindre aux IP sortantes Render si passage
   en plan payant.)
6. **Connect → Drivers** → copier la chaîne :
   `mongodb+srv://kimchi-api:<MOT_DE_PASSE>@<cluster>.mongodb.net/kimchi?retryWrites=true&w=majority`
   - encoder les caractères spéciaux du mot de passe (`@` → `%40`, etc.)
   - garder `/kimchi` à la fin (nom de la base)

## 2. Render (API HTTPS)

1. Compte sur <https://render.com> (GitHub login possible).
2. **New → Blueprint** → autoriser l'accès au repo `jomvick/kimchi`.
   Render lit `render.yaml` à la racine et pré-remplit le service.
3. À la création, Render demande les variables `sync: false` :
   - `MONGO_URI` = chaîne Atlas de l'étape 1.6
   - (`JWT_ACCESS_SECRET` / `JWT_REFRESH_SECRET` sont générés seuls —
     noter leurs valeurs dans le dashboard pour un éventuel usage local)
4. **Apply** → le build tourne (`npm ci && npm run build`, ~2-3 min).
5. L'URL publique est `https://kimchi-api.onrender.com` (plan free :
   cold start ~30-60 s à la première requête après inactivité).

Alternative sans blueprint : **New → Web Service** → repo →
*Root Directory* `api` → *Build Command* `npm ci && npm run build` →
*Start Command* `node dist/server.js` → recopier les env vars du
`render.yaml`.

## 3. Vérifier

```bash
curl https://kimchi-api.onrender.com/health
# {"status":"ok","service":"kimchi-api","db":"connected","uptime":…}
```

`db` doit valoir `connected` — sinon vérifier `MONGO_URI` (Network Access
Atlas + user/password).

## 4. Seed des données de démo

Depuis `api/` en local (les secrets JWT ne sont pas requis par le seed) :

```bash
cd api
MONGO_URI="mongodb+srv://…" npm run seed
```

Idempotent : zones + Chez Awa / Le Baobab + menus + comptes
`chezawa@kimchi.bf` / `admin@kimchi.bf`. Voir README § Tests/seed.

## 5. Brancher l'app

```bash
cd app
flutter run --dart-define=API_URL=https://kimchi-api.onrender.com
flutter build apk --release --dart-define=API_URL=https://kimchi-api.onrender.com
```

`CORS_ORIGINS=*` couvre mobile ; si une version web est déployée, restreindre
aux domaines exacts dans le dashboard Render.

## Variables d'environnement (récap)

| Variable | Où | Notes |
|---|---|---|
| `PORT` | Render (auto) | lu par `env.PORT`, défaut 4000 en local |
| `NODE_ENV` | `production` | activé dans `render.yaml` |
| `MONGO_URI` | secret | chaîne Atlas complète |
| `JWT_ACCESS_SECRET` | généré | 48+ chars, ne jamais committer |
| `JWT_REFRESH_SECRET` | généré | idem, distinct du premier |
| `ACCESS_TOKEN_TTL` | `15m` | access JWT courte durée |
| `REFRESH_TOKEN_TTL_DAYS` | `30` | sessions Mongo |
| `CORS_ORIGINS` | `*` | restreindre si besoin |

## Dépannage

- **`db: disconnected`** → Network Access Atlas (0.0.0.0/0), user existe,
  mot de passe URL-encodé, base `/kimchi` dans l'URI.
- **Crash au boot** → une env var manque ou fait <32 chars
  (`JWT_*_SECRET`) — le serveur refuse de démarrer (validation Zod).
- **503 Render** → cold start du plan free, réessayer après ~1 min.
- **Seed en échec** → `npm approve-scripts mongodb-memory-server` non
  nécessaire ici (seed = prod, pas les tests).
