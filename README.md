# Crate (iOS)

A private, hand-curated music library for iOS—primarily for albums, with lighter cards for artists and songs. Warm editorial design with tactile record-shop details (paper grain, sliding vinyl sleeve, masking-tape tags, sticky-note whole-star ratings, and rubber-stamp discovery dates) plus an espresso **Listening Room** dark mode.

> **Name note:** Working name is **Crate**, with **Canon** saved as the alternative.
> **Spotify note:** Before any public App Store release, verify Spotify's current developer access / Extended Quota policy.

## Quick start on Mac

1. Clone this repository:
   ```bash
   git clone https://github.com/dit0o0o1/crate-ios.git
   cd crate-ios
   open Crate.xcodeproj
   ```
2. In Xcode, select the **Crate** target → **Signing & Capabilities** → pick your Apple ID under **Team** (a free personal team works fine for running on your own iPhone or Simulator).
3. Choose an iPhone Simulator (or your plugged-in iPhone) and press **⌘R**.

## What's in Milestone 1

- **Library Home:** editorial date header, simulated *Now Playing on Spotify* card with one-tap **+ Add**, curated horizontal shelves, saved artists & songs strip, and **Browse All Albums**.
- **All Albums:** balanced 2-column grid and list modes, sort by Date added / Date discovered / Rating / Artist / Release year / Title, tag filter, monthly timeline sections, and catalog numbers (`No. 047`).
- **Album Detail:** animated sliding vinyl sleeve, cover-tinted ambient glow, sticky-note whole-star rating (1–5), liner notes ("Why I love it"), masking-tape tags, rubber-stamp discovered date, dotted-leader track list with favorite hearts, shelf assignment, and full editing.
- **Artists & Songs:** lightweight bottom-sheet cards with portraits/covers, ratings, notes, tags, and related albums/favorites.
- **Shelves:** create, edit, and curate custom shelves with optional mood tags.
- **Search:** instant search *In my Crate* (albums, songs, album tracks, artists, notes, and Browse by Tag) + *On Spotify* demo catalog.
- **Profile:** collection stats, **Warm Paper / Listening Room / System** theme toggle, demo Now Playing switcher, and **Export Library as JSON**.

## Planned Milestone 2

- Live **Spotify OAuth PKCE** sign-in (no server or client secret required).
- Live *Now Playing*, Spotify catalog search, and *Play on Spotify* (Premium).
- **iOS Share Extension** (`Share → Crate` directly from Spotify for any album, artist, or song).
- Optional backend sync (Vercel + MongoDB or Cloud) using the stable UUIDs and `CrateExportSnapshot` JSON schema already built in.
