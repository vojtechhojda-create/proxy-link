#!/usr/bin/env bash
# Připraví platformní složku po klonování: v repozitáři jsou jen ručně psané soubory (lib, test, assets, ...),
# android/ ios/ windows/ macos/ vznikají příkazem flutter create. Použití: bash tools/ci_prepare.sh android|ios|windows|macos
# Proměnná APP_ORG = reverzní doména pro applicationId (např. online.vhojda).
set -euo pipefail
platform="${1:?chybí platforma (android|ios|windows|macos)}"
org="${APP_ORG:?chybí APP_ORG}"

flutter create --project-name proxylink --org "$org" --platforms="$platform" .

# flutter create smí doplnit jen platformní složky; cokoli jiného, co by změnil, se vrací z gitu
git checkout -- . 2>/dev/null || true
# vzorový test z flutter create (counter) by neodpovídal aplikaci a shodil by analyze i testy
rm -f test/widget_test.dart

if [ "$platform" = "android" ]; then
  python3 tools/patch_android.py
fi
