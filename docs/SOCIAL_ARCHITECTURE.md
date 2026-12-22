# Social architecture

```mermaid
flowchart LR
  Mobile[Flutter mobile] --> Auth[Supabase Auth]
  Web[Flutter web] --> Auth
  Mobile --> Data[PostgREST with RLS]
  Web --> Data
  Data --> Social[(Posts, likes, bookmarks, followers)]
  Data --> Messages[(Connections, direct messages, groups)]
  Social --> Notifications[(Notifications)]
  Data --> Storage[Private image storage]
  Notifications --> Realtime[Supabase Realtime]
  Realtime --> Mobile
  Realtime --> Web
```

Replies are posts with a parent ID. Quote posts reference another post. Existing connection requests are the accepted messaging relationship. The old group schema remains in use. Private accounts restrict access to accepted connections. Public posts are readable by signed-in users unless either participant has blocked the other. A private post is owner-only. Bookmarks are private to their owner.

The feed uses a timestamp and UUID cursor. Discover shows recent visible content and Following filters to followed authors. Reports are collected for administrator review. Images use private storage and short-lived signed URLs.

## Current release status

The social client replaces the AI and personal workspace navigation. Retired Flutter source, tests and standalone services are archived outside the Flutter project at `~/veyra-retired-2026-12-22/`. The existing social chat transports are preserved.

Remaining features include video, rich chat attachments for hosted direct messages, live typing and server read receipts, full profile metadata and remote avatar editing, expanded group engagement, full hashtag and mutual-relationship recommendations, notification preferences for every event, session management and moderation administration. A complete production release requires live two-account testing and an iOS build on macOS. Database tests use a disposable PostgreSQL schema, including a representative Storage schema, in place of hosted Supabase.

## Illustrative capacity model

The publication graphic assumes 10,000 daily active users, each opening 20 feeds, sending 10 direct messages, publishing two posts and liking ten posts per day. It uses a 10× peak factor and a 30-day month. The existing feed loads seven metadata queries and one post query for its base load. A media query can additionally request signed image URLs. Application refreshes, group polling, presence events, notification fan-out, indexes, backups and retries add load beyond these base estimates.

- 200,000 feed opens per day generate about 1.6 million base read calls, 18.5 per second average or 185 per second at the assumed peak.
- 220,000 logical writes per day correspond to about 2.55 per second average or 25.5 per second at the assumed peak.
- At 20% of posts containing one 250 KB image, new monthly image storage is approximately 30 GB.
- At 1 KB per message, 2 KB per post and 0.2 KB per like, raw monthly row payload is approximately 4.8 GB.
- If six 250 KB images are downloaded per feed open without caching, media transfer is approximately 300 GB per day.

These are planning estimates. Provider limits and real measurements determine actual capacity and cost.

[LinkedIn image (PNG)](architecture/veyra-architecture-linkedin.png) · [Animated version (GIF)](architecture/veyra-architecture-linkedin.gif)
