# Crate — Architecture & Product Memory

This file records all product, design, and technical decisions for **Crate** so any new conversation or contributor can pick up cleanly without losing context.

## Product Philosophy
- **Working name:** **Crate** *(saved alternative name: **Canon** — keep as backup if there's ever a naming conflict).*
- **Core purpose:** A private, hand-curated music library of **primarily albums**, plus lighter cards for **artists** and **songs**.
- **Anti-bloat rule:** Everything in Crate is added intentionally by the user. **Never** add bulk "import all my Spotify albums" features or auto-seeded fake filler data—that defeats the purpose of a clean, personal canon.

## Locked-In Design System
- **Visual feel:** Warm, cozy, premium editorial magazine + subtle tactile record-shop details.
  - **Light theme ("Warm Paper", default):** `#F4EFE6` paper background, `#FBF8F2` raised surfaces, `#EBE4D8` sunken controls, `#1F1B16` ink, `#5F574D` secondary ink, `#9A9184` tertiary, `#C4532F` terracotta accent, `#D9D0C1` hairline rules, `#E9DCBC` torn masking-tape tags, `#F8EBAE` sticky-note rating.
  - **Dark theme ("Listening Room"):** `#1C1915` warm espresso background with faint amber top glow, `#26221D` raised surfaces, `#EFE6D6` warm cream text (never pure white on pure black), `#D9774F` terracotta accent, `#5C5140` muted tan tape.
- **Typography:** Editorial serif headings (`Newsreader` on web, Apple `New York` on iOS), clean system sans for metadata, monospace (`JetBrains Mono` / SF Mono) for catalog codes (`CRATE No. 001`) and stamps.
- **Tactile details (keep these):**
  - Subtle paper grain across backgrounds.
  - Animated sliding black vinyl disc peeking out from behind the square album cover on Album Detail, with a soft cover-tinted ambient glow.
  - **Whole-star ratings ONLY (1–5, never half stars)** on a slightly tilted yellow sticky note with a top tape strip.
  - Italic serif liner notes ("Why I love it") with a decorative terracotta `❝`.
  - Torn masking-tape tag chips.
  - Round faded-terracotta rubber stamp (`DISCOVERED DD·MM·YY`).
  - Dotted-leader track lists with tappable terracotta favorite hearts.
- **Structure:**
  - **4 tabs:** **Library** (curated shelves as horizontal rows + full *All Albums* grid/list with sorting & monthly grouping), **Shelves**, **Search** (*In my Crate* + *Browse by Tag* + *On Spotify*), and **Profile**.
  - **Albums** get full detail pages; **Artists** and **Songs** use lightweight bottom-sheet cards.
- **Rejected design directions (do NOT re-introduce):** Heavy skeuomorphic turntables / VU meters, Japanese obi strips / Side A–B back-of-sleeve layouts, scrapbook ticket stubs / polaroids, or wooden spine-only shelves that hide album covers.

## Tech Stack & Current Status
- **Active focus — `web/` (Installable Full-Screen PWA):**
  - **Framework:** Next.js 16 (App Router, TypeScript) + **Vanilla CSS** (`web/src/app/globals.css`, no Tailwind).
  - **Hosting:** Vercel (`Root Directory = web`, auto-deploys from `main` on `dit0o0o1/crate-ios`).
  - **Live URL:** `https://web-gold-eight-tjgv2d4i5j.vercel.app`
  - **Database:** MongoDB Atlas (AWS Frankfurt `eu-central-1` via Vercel integration; collections: `users`, `albums`, `artists`, `songs`, `shelves`, strictly segregated per user by `userId: spotifyUserId`).
  - **Auth & Spotify:** Server-side Spotify OAuth 2.0 Authorization Code Flow + `HttpOnly` HMAC-SHA256 signed `crate_session` cookie. Redirect URI: `https://web-gold-eight-tjgv2d4i5j.vercel.app/api/auth/spotify/callback`.
  - **Vercel Env Vars:** `MONGODB_URI`, `SPOTIFY_CLIENT_ID`, `SPOTIFY_CLIENT_SECRET`, `SESSION_SECRET` (optional: `MONGODB_DB`, `NEXT_PUBLIC_APP_URL`).
- **Paused/Frozen — `Crate/` (Native SwiftUI iOS 17+ App):**
  - Frozen intentionally so we don't duplicate UI work during rapid iteration from Windows 11 at $0/year.
  - Keep it untouched in the repo; its JSON schema (`CrateExportSnapshot`) matches `web/`'s MongoDB schema 1-to-1 so we can reconnect and sync it later if/when shipping to the App Store.
  - `.github/workflows/ios-build.yml` only triggers on changes under `Crate/` and builds an unsigned `Crate.ipa`.

## Pinned Reminders
- **Spotify Development Mode limit:** Up to **5 approved users** (add close friends' names & Spotify emails under Spotify Developer Dashboard → **User Management**; owner account must have Spotify Premium). Re-check Spotify's policy before any public launch.
- **User setup:** Developing on Windows 11, using Crate installed on iPhone Home Screen (standalone PWA), located in Tbilisi (prefer AWS Frankfurt `eu-central-1` / Vercel `fra1`).
