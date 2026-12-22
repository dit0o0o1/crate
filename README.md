# Crate (iOS)

A private, hand-curated music library for iOS—primarily for albums, with lighter cards for artists and songs. Warm editorial design with tactile record-shop details (paper grain, sliding vinyl sleeve, masking-tape tags, sticky-note whole-star ratings, and rubber-stamp discovery dates) plus an espresso **Listening Room** dark mode.

> **Name note:** Working name is **Crate**, with **Canon** saved as the alternative.
> **Spotify note:** Spotify Development Mode / Personal tier is intended for personal use (up to 5 approved users) and requires a Spotify Premium account to create an app. Check Spotify's policy before any public App Store release.

## Quick start on Mac

1. Clone or pull this repository:
   ```bash
   git clone https://github.com/dit0o0o1/crate-ios.git
   cd crate-ios
   open Crate.xcodeproj
   ```
   *(Already cloned? Run `git pull` inside `crate-ios` and press **⌘R** in Xcode.)*
2. In Xcode, select the **Crate** target → **Signing & Capabilities** → pick your Apple ID under **Team**.
3. Choose your iPhone (or a Simulator) and press **⌘R**.

## Connecting your real Spotify account (Milestone 2)

1. Open [developer.spotify.com/dashboard](https://developer.spotify.com/dashboard) and sign in with your Spotify Premium account.
2. Click **Create app**:
   - **App name:** `Crate`
   - **Redirect URI:** `crate-spotify-auth://callback`
   - Check **Web API** and click **Save**.
3. Open **Settings** on your new app and copy the **Client ID**.
4. In Crate on your iPhone, go to **Profile → Spotify Integration**, paste the **Client ID**, and tap **Sign in with Spotify**.

### Adding whatever you have open in Spotify
- **What's playing now:** Swipe back to Crate (or pull down to refresh) and tap **+ Add** on the *Now playing / Recently played on Spotify* bar. Full album artwork and tracklist are fetched automatically.
- **Anything open in Spotify (zero setup):** Tap **Share → Copy Link** in Spotify, switch to Crate, and tap **Paste** on Library Home or Search.
- **Direct `Share → Add to Crate` inside Spotify's Share Sheet (optional 30-second Apple Shortcut):**
  1. Open Apple's **Shortcuts** app on your iPhone → tap **+** → name it **Add to Crate**.
  2. Tap the **ⓘ** info button at the bottom → turn on **Show in Share Sheet** (accepts URLs and Text).
  3. Add one action: **URL** → set to `crate://import?url=` followed by **Shortcut Input**, then add **Open URLs**.
  4. Now in Spotify, tapping **Share → Add to Crate** jumps straight to Crate's *Add to Crate* sheet with that album, artist, or song pre-filled.

## What's built

- **Milestone 1:** Editorial Library Home, All Albums (grid + list + sorting + monthly grouping), Album Detail (sliding vinyl, sticky-note whole-star rating, liner notes, masking-tape tags, rubber-stamp discovered date, dotted-leader tracks with favorite hearts), lightweight Artist & Song cards, Shelves, Search, Listening Room dark mode, and JSON backup export.
- **Milestone 2:** Spotify OAuth 2.0 PKCE (`ASWebAuthenticationSession` + Keychain), live Now Playing / Recently Played, live Spotify catalog search with full album tracklist hydration, *Play on Spotify* (with automatic Spotify app fallback), zero-prompt Paste Spotify Link, and `crate://import` deep links (including `spotify.link` short links).
