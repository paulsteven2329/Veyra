# Veyra

**Express. Connect. Discover.**

Veyra is a social networking and messaging application with an emerald interface and an interactive connection graph.

## Run

Configure `.env` using `.env.example`. Keep the Google web client ID and Supabase publishable key. Existing Google OAuth settings and registered Android signing fingerprints continue to apply.

Apply the database migration described in [Social database setup](supabase/SOCIAL_SETUP.md).

```bash
flutter pub get
./tool/run_web
```

Open http://localhost:7357. For Android, use `./tool/run_dev` with a connected device, or build a debug APK using `./tool/build_dev_apk.sh`.

## Architecture

Flutter native and web share the social feed, post composer and Explore interface. Supabase Auth supplies identity. PostgreSQL policies enforce post visibility, relationship authorization and account ownership. Supabase Realtime provides engagement and notification updates. Private Storage holds post images. Existing accepted connections, direct messages and group membership remain in their original tables.

See [social architecture and release status](docs/SOCIAL_ARCHITECTURE.md), [architecture graphic](docs/architecture/veyra-architecture-linkedin.png) and [animated graphic](docs/architecture/veyra-architecture-linkedin.gif).

## Archived projects

The retired projects and historical files have been moved outside the Flutter directory to `~/veyra-retired-2026-12-22/`. The separate repository history and local model files are preserved there. Existing hosted services and database records can be retired independently using the database guide.
