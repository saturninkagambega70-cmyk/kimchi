# Tester Kimchi sur un téléphone Android

Toutes les commandes sont à lancer depuis un terminal dans le dossier indiqué.
Le téléphone doit être branché en USB avec **Options développeur → Débogage USB**
activé, et il faut accepter la fenêtre « Autoriser le débogage USB » sur l'appareil.

## 0. Vérifier le téléphone (n'importe quel dossier)

```bash
adb devices
# doit afficher une ligne avec "device" (pas "unauthorized")
adb get-serialno
```

Si la ligne est `unauthorized` : débrancher/rebrancher, puis accepter la
dialogue sur le téléphone. Si rien n'apparaît : changer de câble (données,
pas seulement charge) et réactiver le débogage USB.

## 1. `kimchi/` — racine du projet

```bash
cd ~/Documents/mobile/kimchi
git pull --ff-only
git status -sb
```

L'API de démo est déjà déployée : `https://kimchi-api-5jn7.onrender.com`.
Pour la vérifier avant toute installation :

```bash
curl https://kimchi-api-5jn7.onrender.com/health
# {"status":"ok","service":"kimchi-api","db":"connected",...}
```

## 2. `kimchi/app/` — application Flutter

### 2.1 Installer la version release (déjà construite, URL de prod embarquée)

```bash
cd ~/Documents/mobile/kimchi/app
sha256sum build/app/outputs/flutter-apk/app-release.apk
adb install -r build/app/outputs/flutter-apk/app-release.apk
adb shell am start -n bf.kimchi.app/.MainActivity
```

Empreinte de l'APK construit avec les dernières modifications (menu restaurant,
carte GPS, checkout invité) : `c30a97f03e88dbe842daca00cc03efb2f5545a5535024cf6adbe381400fa1edf`.
Les anciennes versions citées dans l'issue #11 (`575924bb…`, `81dd8b91…`, etc.)
ne contiennent pas ces ajouts : installer celle-ci.

Désinstaller / réinstaller proprement :

```bash
adb uninstall bf.kimchi.app
adb install build/app/outputs/flutter-apk/app-release.apk
```

### 2.2 Reconstruire l'APK release (si le code a changé)

```bash
cd ~/Documents/mobile/kimchi/app
flutter pub get
flutter build apk --release \
  --dart-define=API_URL=https://kimchi-api-5jn7.onrender.com
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

Vérifier que la bonne URL est bien dans le binaire :

```bash
strings build/app/outputs/flutter-apk/app-release.apk \
  | grep -m3 'kimchi-api-5jn7.onrender.com'
```

Vérifier la signature et la version :

```bash
APKSIGNER=$(ls ~/Android/Sdk/build-tools/*/apksigner | tail -1)
"$APKSIGNER" verify build/app/outputs/flutter-apk/app-release.apk
AAPT=$(ls ~/Android/Sdk/build-tools/*/aapt | tail -1)
"$AAPT" dump badging build/app/outputs/flutter-apk/app-release.apk | head -3
```

### 2.3 Lancer en debug (hot reload, logs) sur le téléphone

```bash
cd ~/Documents/mobile/kimchi/app
flutter run -d $(adb get-serialno) \
  --dart-define=API_URL=https://kimchi-api-5jn7.onrender.com
```

Dans le terminal Flutter : `r` = hot reload, `R` = hot restart, `q` = quitter.

Logs et capture d'écran :

```bash
adb logcat | grep -i flutter          # logs de l'app en debug
adb shell screencap -p /sdcard/kimchi.png
adb pull /sdcard/kimchi.png ~/kimchi-phone.png
```

### 2.4 tester avec une API locale (option)

Sur le PC, dans `kimchi/api/` (voir §3), puis dans `kimchi/app/` :

```bash
# Port 4000 du PC redirigé vers le téléphone par le câble USB
adb reverse tcp:4000 tcp:4000
flutter run -d $(adb get-serialno) \
  --dart-define=API_URL=http://localhost:4000
```

Ou, si le PC et le téléphone sont sur le même Wi-Fi :

```bash
hostname -I                     # ex. 192.168.1.23
flutter run -d $(adb get-serialno) \
  --dart-define=API_URL=http://192.168.1.23:4000
```

Le manifeste **debug/profile** autorise le HTTP clair ; le build release reste
HTTPS strict. Le téléphone doit rester déverrouillé pendant les tests.

## 3. `kimchi/api/` — API locale (facultative)

```bash
cd ~/Documents/mobile/kimchi/api
cp .env.example .env
# Éditer .env : MONGO_URI + JWT_ACCESS_SECRET / JWT_REFRESH_SECRET (48+ chars)
npm ci
npm run seed          # zones, Chez Awa, Le Baobab, menus, 3 comptes de test
npm run dev           # http://localhost:4000/health
```

Vérifications :

```bash
npm run typecheck
npm test
curl localhost:4000/health
curl 'localhost:4000/api/v1/restaurants?page=1&limit=3'
```

## 4. `kimchi/docs/` — documents de soutenance

```bash
cd ~/Documents/mobile/kimchi/docs
ls -lh design.pdf report.pdf slides.pdf
# régénérer depuis les sources Markdown :
python3 /tmp/opencode/make_design_pdf.py   # si le script est encore présent
```

## Comptes de démonstration

| Rôle | Email | Mot de passe |
|---|---|---|
| Client | `client@kimchi.bf` | `Client1234!` |
| Restaurant (Chez Awa) | `chezawa@kimchi.bf` | `Resto1234!` |
| Admin | `admin@kimchi.bf` | `Admin1234!` |

## Parcours à valider sur le téléphone

1. **Invité** : écran d'accueil → zone Ouaga 2000 → 2 restaurants → recherche → fiche restaurant → ajouter un plat au panier.
2. **Client** : Profil → Se connecter (`client@kimchi.bf`) → adresse + téléphone → commande → suivi par checkpoints réels.
3. **Restaurant** : se connecter avec `chezawa@kimchi.bf` → Espace restaurant :
   - la file affiche **qui a commandé** (nom + téléphone), le repère et les plats ;
   - accepter la commande, la faire avancer (`placed → accepted → preparing → ready`) ;
   - ouvrir la tuile **Menu** : catégories, plats, prix XOF, bascule Disponible/Indisponible, ajout/édition/suppression d'un plat. Vérifier qu'une modification apparaît ensuite dans le catalogue client.
4. **Admin** : `admin@kimchi.bf` → vue d'ensemble (compteurs, CA).
5. **Langue** : Profil → Langue → FR/EN (le changement est immédiat et persisté).

## Problèmes fréquents

- `adb devices` vide → câble de données / débogage USB / dialogue RSA sur le téléphone.
- Écran noir ou « connexion impossible » → vérifier `curl .../health` et l'URL passée à `--dart-define`.
- `INSTALL_FAILED_UPDATE_INCOMPATIBLE` → `adb uninstall bf.kimchi.app` puis réinstaller.
- Écran verrouillé → déverrouiller le téléphone avant `am start` ou `flutter run`.
