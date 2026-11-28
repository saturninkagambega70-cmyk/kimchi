# Kimchi

Application de livraison de repas — projet de classe **Advanced Mobile Development**
(Flutter + BLoC · Node.js + Express + MongoDB · Clean Architecture).

Ex-produit **Ribo**, adapté au project book : même UI, même nom de domaine
(marketplace client / restaurant / admin), stack imposée par le cours.

## Structure

```
api/    API REST — Node 24, Express 5, Mongoose, TypeScript strict, Zod
app/    App mobile — Flutter, flutter_bloc, go_router, get_it, dio
docs/   design.pdf, report.pdf, slides.pdf, plans
```

## Démarrage rapide

```bash
# API (port 4000)
cd api && cp .env.example .env   # remplir MONGO_URI + secrets JWT
npm install && npm run dev

# App (port — émulateur/appareil)
cd app && flutter pub get && flutter run \
  --dart-define=API_URL=http://localhost:4000
```

## État

- [x] `app/` : UI Kimchi complète (ex-Ribo), `flutter analyze` clean
- [x] `api/` : squelette `/health`, erreurs uniformes, env validé
- [ ] Auth register/login/refresh/logout (jalon M2)
- [ ] Features complètes (jalon M3)
- [ ] i18n FR/EN + release APK (jalon M4)

Voir `AGENTS.md` (règles + état), `docs/design.md` (design M1), `docs/plan-migration.md` §6 (reste à faire exhaustif).
