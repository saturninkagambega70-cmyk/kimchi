Mise à jour [M4] Build APK release + installation sur téléphone réel (#11)

APK final reconstruit après les dernières modifications (carte GPS affichée dès l'ouverture, dashboard Menu restaurateur, snapshot client sur la file de commandes, checkout invité) :

- `flutter build apk --release --dart-define=API_URL=https://kimchi-api-5jn7.onrender.com`
- APK : `app/build/app/outputs/flutter-apk/app-release.apk` (~60 Mo, signature v2 vérifiée, versionName 1.0.0)
- sha256 : `c30a97f03e88dbe842daca00cc03efb2f5545a5535024cf6adbe381400fa1edf`
- URL embarquée vérifiée : `https://kimchi-api-5jn7.onrender.com` uniquement (ancienne URL absente)
- `GET /health` → `db: connected`

Vérifications locales : `flutter analyze` propre, `flutter test` 230/230 verts.

Nouveautés à parcourir sur l'appareil :
1. Client : ouvrir la carte depuis l'accueil → le point GPS bleu apparaît sans toucher « Ma position » ; passer commande et payer.
2. Restaurateur (`chezawa@kimchi.bf`) : Espace restaurant → la carte de commande affiche le client, le repère et les plats ; faire avancer le statut ; ouvrir la tuile **Menu** et modifier un plat/une disponibilité.
3. Admin (`admin@kimchi.bf`) : Tableau de bord.

Reste bloqué côté humain : `adb devices` est vide dans mon environnement (seuls Linux et Chrome sont détectés), donc je ne peux pas installer l'APK ni parcourir les 2 rôles sur un vrai téléphone, ni vérifier perf/crash. Brancher un appareil Android avec débogage USB activé, puis suivre `docs/test-phone.md` (mise à jour avec le parcours Menu et l'empreinte de l'APK). Dès que l'appareil est connecté, je peux guider l'installation et le scénario de démonstration.
