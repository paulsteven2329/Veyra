#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ "${1:-}" != "--serve-only" ]]; then
  flags=()
  if [[ -f .env ]]; then
    for name in NEXT_PUBLIC_SUPABASE_URL NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY GOOGLE_WEB_CLIENT_ID; do
      value="$(sed -n "s/^$name=//p" .env | head -1)"
      if [[ "$name" == NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY && -n "$value" && "$value" != sb_publishable_* ]]; then
        echo 'Use a Supabase publishable key for Flutter web.' >&2
        exit 1
      fi
      flags+=("--dart-define=$name=$value")
    done
  fi
  flutter build web --no-web-resources-cdn --no-wasm-dry-run "${flags[@]}"
fi
if [[ "${1:-}" == "--build-only" ]]; then exit 0; fi
exec python3 tool/web_host.py
