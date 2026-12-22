#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

if [[ ! -f .env ]]; then
  echo "Create .env with NEXT_PUBLIC_SUPABASE_URL and NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY."
  exit 1
fi

url="$(sed -n 's/^NEXT_PUBLIC_SUPABASE_URL=//p' .env | tail -n 1)"
key="$(sed -n 's/^NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY=//p' .env | tail -n 1)"
google_client_id="$(sed -n 's/^GOOGLE_WEB_CLIENT_ID=//p' .env | tail -n 1)"
if [[ -z "$url" || -z "$key" ]]; then
  echo ".env must contain NEXT_PUBLIC_SUPABASE_URL and NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY."
  exit 1
fi

exec flutter run \
  --dart-define="NEXT_PUBLIC_SUPABASE_URL=$url" \
  --dart-define="NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY=$key" \
  --dart-define="GOOGLE_WEB_CLIENT_ID=$google_client_id" \
  "$@"
