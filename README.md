# Crate — Private Music Library (iOS + PWA)

A private, hand-curated music library for the albums, artists, and songs you truly love. Warm editorial design (*Warm Paper* light mode + *Listening Room* espresso dark mode) with tactile record-shop details (paper grain, animated sliding vinyl sleeve, masking-tape tags, sticky-note whole-star ratings, rubber-stamp discovery dates, and dotted-leader track lists).

This monorepo contains both:
- **`Crate/`** — Native **SwiftUI + SwiftData** iPhone app (iOS 17+).
- **`web/`** — Full-screen installable **Next.js PWA + MongoDB Atlas backend** for sharing with close friends via Vercel (with instant auto-updates at \$0/year).

> **Name note:** Working name is **Crate**, with **Canon** saved as the alternative.
> **Spotify note:** Spotify Development Mode / Personal tier supports up to **5 approved users** (add friends' names & Spotify emails under **User Management** in your Spotify Developer Dashboard). Check Spotify's policy before any public release.

---

## Deploying the PWA on Vercel + MongoDB (for close friends)

1. In [Vercel](https://vercel.com), click **Add New → Project** and import `dit0o0o1/crate-ios`.
2. Set **Root Directory** to `web`.
3. Add these **Environment Variables** in Vercel:
   - `MONGODB_URI` — your MongoDB Atlas connection string
   - `MONGODB_DB` — `crate` *(optional, defaults to `crate`)*
   - `SPOTIFY_CLIENT_ID` — from your Spotify Developer Dashboard app
   - `SPOTIFY_CLIENT_SECRET` — from your Spotify Developer Dashboard app
   - `SESSION_SECRET` — any long random string (e.g. 32+ random characters)
4. Deploy! Copy your live Vercel URL (e.g. `https://crate-xxx.vercel.app`).
5. In [developer.spotify.com/dashboard](https://developer.spotify.com/dashboard) → your **Crate** app → **Settings → Redirect URIs**, add:
   ```
   https://<your-vercel-domain>/api/auth/spotify/callback
   ```
6. Add up to 4 close friends under **User Management** in your Spotify Developer Dashboard, send them your Vercel URL, and have them tap **Share → Add to Home Screen** in iPhone Safari for the full-screen standalone app!

---

## Installing native SwiftUI updates from Windows 11 (`.ipa`)

1. Open the **Actions** tab on GitHub (`dit0o0o1/crate-ios`) → **iOS Build & IPA**.
2. Click the latest run (or click **Run workflow** to trigger one on demand) and download the **`Crate-iOS-unsigned-ipa`** artifact.
3. Install `Crate.ipa` onto your USB-connected iPhone from Windows 11 using **Sideloadly** or **AltServer** (free Apple ID refreshes every 7 days).
   - *(Optional: add `SPOTIFY_CLIENT_ID` under GitHub **Settings → Secrets and variables → Actions** so builds pre-fill your Client ID automatically.)*

## Running native SwiftUI on Mac (Xcode)

```bash
git clone https://github.com/dit0o0o1/crate-ios.git
cd crate-ios
open Crate.xcodeproj
```
Select the **Crate** target → **Signing & Capabilities** → pick your Apple ID under **Team**, choose your iPhone, and press **⌘R**.
