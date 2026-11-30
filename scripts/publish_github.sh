#!/usr/bin/env bash
# Publie le commit courant et l'APK release sur GitHub.
# Le token n'est jamais affiché : il est lu depuis GITHUB_TOKEN ou
# ~/.config/kimchi_github_token (PAT avec droit "repo" / Contents: write).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
REPO="saturninkagambega70-cmyk/kimchi"
REMOTE="kimchi-new"
APK="$ROOT/app/build/app/outputs/flutter-apk/app-release.apk"
TAG="v1.0.0"

TOKEN="${GITHUB_TOKEN:-}"
if [[ -z "$TOKEN" && -f "$HOME/.config/kimchi_github_token" ]]; then
  TOKEN="$(tr -d '\r\n' < "$HOME/.config/kimchi_github_token")"
fi
if [[ -z "$TOKEN" ]]; then
  echo "ERREUR: aucun token. Définissez GITHUB_TOKEN ou écrivez-le dans ~/.config/kimchi_github_token" >&2
  exit 1
fi
if [[ ! -f "$APK" ]]; then
  echo "ERREUR: APK introuvable: $APK" >&2
  exit 1
fi

cd "$ROOT"
if ! git remote get-url "$REMOTE" >/dev/null 2>&1; then
  git remote add "$REMOTE" "https://github.com/$REPO.git"
fi

BRANCH="feature/kimchi-complete"
echo "Push de main vers $REPO:$BRANCH..."
git -c http.extraHeader="Authorization: Bearer $TOKEN" \
  push -u "$REMOTE" "main:$BRANCH"

echo "Ouverture de la PR $BRANCH -> main (si absente)..."
PR_URL="$(curl -fsS -H "Authorization: Bearer $TOKEN" \
  -H 'Content-Type: application/json' \
  -d "{\"title\":\"Kimchi complet — menu restaurateur, GPS, checkout invité, partner\",\"head\":\"$BRANCH\",\"base\":\"main\",\"body\":\"Apporte tout le projet Kimchi : client, restaurateur, admin, API et APK release.\"}" \
  "https://api.github.com/repos/$REPO/pulls" \
  | python3 -c 'import json,sys; print(json.load(sys.stdin).get("html_url",""))' 2>/dev/null || true)"
if [[ -n "$PR_URL" ]]; then
  echo "PR: $PR_URL"
else
  echo "PR déjà existante ou non créée (vérifiez sur GitHub)."
fi

echo "Recherche de la release $TAG..."
UPLOAD_URL="$(curl -fsS -H "Authorization: Bearer $TOKEN" \
  "https://api.github.com/repos/$REPO/releases/tags/$TAG" \
  | python3 -c 'import json,sys; print(json.load(sys.stdin).get("upload_url",""))' 2>/dev/null || true)"

if [[ -z "$UPLOAD_URL" ]]; then
  echo "Création de la release $TAG..."
  UPLOAD_URL="$(curl -fsS -H "Authorization: Bearer $TOKEN" \
    -H 'Content-Type: application/json' \
    -d "{\"tag_name\":\"$TAG\",\"name\":\"Kimchi 1.0.0 — APK\",\"body\":\"APK release, API: https://kimchi-api-5jn7.onrender.com\"}" \
    "https://api.github.com/repos/$REPO/releases" \
    | python3 -c 'import json,sys; print(json.load(sys.stdin)["upload_url"])')"
fi

UPLOAD_URL="${UPLOAD_URL%%\{*}"
echo "Upload de l'APK ($(du -h "$APK" | cut -f1))..."
curl -fsS -H "Authorization: Bearer $TOKEN" \
  -H 'Content-Type: application/vnd.android.package-archive' \
  --data-binary @"$APK" "${UPLOAD_URL}?name=app-release.apk" \
  | python3 -c 'import json,sys; d=json.load(sys.stdin); print("OK:", d.get("browser_download_url",""))'
