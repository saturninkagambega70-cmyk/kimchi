# Plan de migration — Ribo → Kimchi (projet de classe)

> Migration du produit **Ribo** (repo `Ribo/`, marketplace de livraison de repas)
> vers le projet de classe **Kimchi** (repo `jomvick/Quiz-app`, ex-« maquettes de
> quiz »). Le nom produit passe de Ribo à **Kimchi** ; l'UI est conservée.

## 1. Ce qui a été fait (2026-11-28)

| Étape | Détail |
|---|---|
| Ancien repo | `github.com/jomvick/Quiz-app` contenait des maquettes de quiz de maths (3 commits). **Archivé** sur la branche `archive/maquettes-quiz` avant remplacement — rien n'est perdu. |
| Nouveau repo | Même URL `Quiz-app.git`, nouvelle histoire : `api/` + `app/` + `docs/` + `.github/workflows/` à la racine. |
| `app/` | Copie de `client/ribo-client` (Flutter, 51 fichiers dart, UI complète) renommée **kimchi**. `flutter pub get` + `flutter analyze` : **0 issue**. |
| `api/` | Squelette Express 5 + Mongoose + TypeScript strict + Zod + helmet + rate-limit. `GET /health` fonctionnel, format d'erreur uniforme, config env validée au boot. |
| `docs/` | `plan-adaptation.md` (cadrage complet M0→M4) + ce plan de migration. |

## 2. Renommage ribo → kimchi (app/)

Remplacement global `Ribo`→`Kimchi`, `ribo`→`kimchi`, `RIBO`→`KIMCHI` sur tous
les fichiers texte, puis corrections manuelles :

| Élément | Avant | Après |
|---|---|---|
| Package pub | `ribo_client` | `kimchi_client` |
| Nom affiché | `Ribo Client` / `ribo_client` | `Kimchi` |
| Android | `bf.ribo.ribo_client` | `bf.kimchi.app` (namespace + applicationId + label) |
| iOS | `bf.ribo.riboClient` | `bf.kimchi.app` (bundle id + display name) |
| Classes Dart | `RiboApp`, `RiboTheme`, `RiboColors`, `RiboMark`… | `KimchiApp`, `KimchiTheme`, `KimchiColors`, `KimchiMark`… |
| Fichiers | `ribo_layout.dart`, `ribo_map.dart`, `ribo_icons.dart`, `ribo_mark.dart` | `kimchi_*.dart` |
| Assets | `assets/images/ribo_mascot*.png/jpg` | `kimchi_mascot*` |
| Clés persistées | `ribo_onboarded`, `ribo_zone_id`, `ribo_saved_addresses` | `kimchi_*` |
| Commentaires/doc | « Ribo — … » | « Kimchi — … » |

Fichiers scratch de dev exclus de la copie : `crop_*.png`, `inspect_*.png`,
`diff13.png`, `scratch_*.png`, `process_mascots.py`, `PORTAGE.md`.

## 3. État de conformité au project book

| Exigence | État |
|---|---|
| P1 monorepo `api/`+`app/`+`docs/`+CI | ✅ structure en place (CI à compléter) |
| A1–A5 base API (Express 5, TS strict, env validé, erreur uniforme) | ✅ squelette |
| A6–A14 auth/authz/resources/tests/déploiement | ⬜ jalons M2–M4 |
| F1–F14 app (BLoC, go_router, get_it, dio, secure storage…) | ⬜ refonte interne à faire — UI déjà conforme visuellement |
| M0 sujet + repo + instructor | ⬜ à faire : soumettre la proposition « own topic » |
| M1 `docs/design.pdf` | ⬜ réutiliser PRD/stories/architecture Ribo |

## 4. Prochaines étapes (ordre)

1. **M0** : inviter l'instructeur, créer le board issues, soumettre le sujet
   (proposition 1 page dans `docs/plan-adaptation.md` §1).
2. **M1** : rédiger `docs/design.pdf` depuis `plan-adaptation.md` §2–§4.
3. **M2 skeleton** : module `auth` complet (register/login/refresh/logout,
   Argon2id, refresh rotatif hashé) + `GET /restaurants` + première liste
   dans l'app branchée sur l'API (`--dart-define=API_URL`) + déploiement.
4. **M3** : features (catalog→cart→orders→suivi, espace restaurant),
   authz tests, pagination/recherche, optimistic updates, bloc_tests.
5. **M4** : i18n EN, APK release, `report.pdf`, `slides.pdf`, vidéo, tag
   `v1.0.0`.

## 5. Rollback

L'ancien projet reste disponible : `git fetch origin archive/maquettes-quiz`
depuis n'importe quel clone, ou branche `archive/maquettes-quiz` sur GitHub.
