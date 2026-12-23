# Crate — Current Snapshot & Context

This file summarizes **what is currently built and deployed** so a new conversation can pick up cleanly. Nothing here is locked in—all design choices, structure, naming, and tech decisions are open to change as you test and iterate.

## Current Product Direction
- **Working name:** **Crate** *(also keeping **Canon** in mind as an alternative).*
- **Core idea:** A private, curated music library of primarily albums, plus lighter cards for artists and songs.
- **Current curation preference:** Manual, intentional additions (not bulk-importing an entire Spotify library, and no auto-seeded filler data).

## Current Design (Default Today)
- **Visual direction so far:** Warm editorial aesthetic with subtle tactile touches.
  - **Light theme ("Warm Paper", current default):** `#F4EFE6` paper background, `#FBF8F2` raised surfaces, `#EBE4D8` sunken controls, `#1F1B16` ink, `#5F574D` secondary ink, `#9A9184` tertiary, `#C4532F` terracotta accent, `#D9D0C1` hairline rules, `#E9DCBC` masking-tape tags, `#F8EBAE` sticky-note rating.
  - **Dark theme ("Listening Room"):** `#1C1915` warm espresso background with faint amber top glow, `#26221D` raised surfaces, `#EFE6D6` warm cream text, `#D9774F` terracotta accent, `#5C5140` muted tan tape.
- **Typography:** Editorial serif headings (`Newsreader` on web, Apple `New York` on iOS), system sans for metadata, monospace (`JetBrains Mono` / SF Mono) for catalog numbers (`CRATE No. 001`) and date stamps.
- **Tactile details currently implemented:**
  - Subtle paper grain background.
  - Animated sliding black vinyl disc peeking out from behind the square album cover on Album Detail, with a soft cover-tinted ambient glow.
  - Whole-star ratings (1–5) on a slightly tilted yellow sticky note with a top tape strip.
  - Italic serif liner notes ("Why I love it") with a terracotta `❝`.
  - Masking-tape tag chips, rubber-stamp `DISCOVERED` date, and dotted-leader track lists with tappable favorite hearts.
- **Current layout:**
  - **4 tabs:** **Library** (curated shelves as horizontal rows + *All Albums* grid/list with sorting & monthly grouping), **Shelves**, **Search** (*In my Crate* + *Browse by Tag* + *On Spotify*), and **Profile**.
  - Full detail pages for **Albums**; lightweight bottom-sheet cards for **Artists** and **Songs**.
- **Previously explored & passed on (for context):** Earlier mockups for heavy skeuomorphic turntables/VU meters, Japanese obi strips/Side A–B sleeve backs, scrapbook ticket stubs/polaroids, and spine-only wooden shelves were tried and passed on in favor of the cleaner editorial baseline above.

## Current Tech Stack & Deployment
- **Active workspace — `web/` (Installable PWA):**
  - **Framework:** Next.js 16 (App Router, TypeScript) + Vanilla CSS (`web/src/app/globals.css`).
  - **Hosting:** Vercel (`Root Directory = web`, auto-deploys from `main` on `dit0o0o1/crate-ios`).
  - **Live URL:** `https://web-gold-eight-tjgv2d4i5j.vercel.app`
  - **Database:** MongoDB Atlas (AWS Frankfurt `eu-central-1` via Vercel integration; collections: `users`, `albums`, `artists`, `songs`, `shelves`, segregated per user by `userId: spotifyUserId`).
  - **Auth & Spotify:** Server-side Spotify OAuth 2.0 Authorization Code Flow + `HttpOnly` HMAC-SHA256 signed `crate_session` cookie. Redirect URI: `https://web-gold-eight-tjgv2d4i5j.vercel.app/api/auth/spotify/callback`.
  - **Vercel Env Vars:** `MONGODB_URI`, `SPOTIFY_CLIENT_ID`, `SPOTIFY_CLIENT_SECRET`, `SESSION_SECRET` (optional: `MONGODB_DB`, `NEXT_PUBLIC_APP_URL`).
- **On pause for now — `Crate/` (Native SwiftUI iOS 17+ App):**
  - Left in the repo as-is while focusing on faster iteration with the PWA from Windows 11.
  - Its JSON schema (`CrateExportSnapshot`) matches `web/`'s MongoDB schema so it can be reconnected or synced later if desired.
  - `.github/workflows/ios-build.yml` only triggers on changes under `Crate/` and builds an unsigned `Crate.ipa`.

## Notes & Reminders
- **Spotify Development Mode limit:** Currently allows up to **5 approved users** (friends added under Spotify Developer Dashboard → **User Management**; owner account needs Spotify Premium). Worth revisiting Spotify's current policy before any wider/public release.
- **Current setup:** Working from Windows 11, testing Crate as a Home Screen PWA on iPhone, located in Tbilisi (using AWS Frankfurt `eu-central-1`).
