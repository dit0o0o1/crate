import { getDb } from "./mongodb";
import type { CrateItemKind, SpotifyCatalogItem, SpotifyTrackStub } from "./types";

const SPOTIFY_ACCOUNTS = "https://accounts.spotify.com";
const SPOTIFY_API = "https://api.spotify.com/v1";

export const SPOTIFY_SCOPES = [
  "user-library-read", "user-follow-read", "playlist-read-private", "playlist-read-collaborative",
  "user-read-currently-playing",
  "user-read-recently-played",
  "user-read-playback-state",
  "user-modify-playback-state",
].join(" ");

export function isSpotifyConfigured(): boolean {
  return Boolean(process.env.SPOTIFY_CLIENT_ID && process.env.SPOTIFY_CLIENT_SECRET);
}

export function getRedirectUri(origin: string): string {
  const base = (process.env.NEXT_PUBLIC_APP_URL || origin).replace(/\/$/, "");
  return `${base}/api/auth/spotify/callback`;
}

export function buildAuthorizeUrl(origin: string, state: string): string {
  const clientId = process.env.SPOTIFY_CLIENT_ID;
  if (!clientId) throw new Error("SPOTIFY_CLIENT_ID is not set.");
  const params = new URLSearchParams({
    client_id: clientId,
    response_type: "code",
    redirect_uri: getRedirectUri(origin),
    scope: SPOTIFY_SCOPES,
    state,
  });
  return `${SPOTIFY_ACCOUNTS}/authorize?${params.toString()}`;
}

interface TokenResponse {
  access_token: string;
  expires_in: number;
  refresh_token?: string;
}

export async function exchangeCodeForTokens(code: string, origin: string): Promise<TokenResponse> {
  const clientId = process.env.SPOTIFY_CLIENT_ID!;
  const clientSecret = process.env.SPOTIFY_CLIENT_SECRET!;
  const basic = Buffer.from(`${clientId}:${clientSecret}`).toString("base64");

  const res = await fetch(`${SPOTIFY_ACCOUNTS}/api/token`, {
    method: "POST",
    headers: {
      Authorization: `Basic ${basic}`,
      "Content-Type": "application/x-www-form-urlencoded",
    },
    body: new URLSearchParams({
      grant_type: "authorization_code",
      code,
      redirect_uri: getRedirectUri(origin),
    }),
  });

  if (!res.ok) {
    const text = await res.text();
    throw new Error(`Spotify token exchange failed (${res.status}): ${text}`);
  }
  return (await res.json()) as TokenResponse;
}

async function refreshAccessToken(refreshToken: string): Promise<TokenResponse> {
  const clientId = process.env.SPOTIFY_CLIENT_ID!;
  const clientSecret = process.env.SPOTIFY_CLIENT_SECRET!;
  const basic = Buffer.from(`${clientId}:${clientSecret}`).toString("base64");

  const res = await fetch(`${SPOTIFY_ACCOUNTS}/api/token`, {
    method: "POST",
    headers: {
      Authorization: `Basic ${basic}`,
      "Content-Type": "application/x-www-form-urlencoded",
    },
    body: new URLSearchParams({
      grant_type: "refresh_token",
      refresh_token: refreshToken,
    }),
  });

  if (!res.ok) {
    const text = await res.text();
    throw new Error(`Spotify refresh failed (${res.status}): ${text}`);
  }
  return (await res.json()) as TokenResponse;
}

interface StoredSpotifyUser {
  spotifyUserId: string;
  displayName: string;
  avatarUrl?: string | null;
  accessToken: string;
  refreshToken: string;
  expiresAt: Date;
}

export async function upsertSpotifyUser(profile: {
  id: string;
  displayName: string;
  avatarUrl?: string | null;
  accessToken: string;
  refreshToken: string;
  expiresIn: number;
}): Promise<void> {
  const db = await getDb();
  const expiresAt = new Date(Date.now() + profile.expiresIn * 1000);
  await db.collection<StoredSpotifyUser>("users").updateOne(
    { spotifyUserId: profile.id },
    {
      $set: {
        spotifyUserId: profile.id,
        displayName: profile.displayName,
        avatarUrl: profile.avatarUrl ?? null,
        accessToken: profile.accessToken,
        refreshToken: profile.refreshToken,
        expiresAt,
      },
    },
    { upsert: true }
  );
}

export async function getValidSpotifyAccessToken(userId: string): Promise<string> {
  const db = await getDb();
  const user = await db.collection<StoredSpotifyUser>("users").findOne({ spotifyUserId: userId });
  if (!user) throw new Error("Spotify account not found. Please sign in again.");

  const expiresAtMs = new Date(user.expiresAt).getTime();
  if (Date.now() + 60_000 < expiresAtMs) {
    return user.accessToken;
  }

  const refreshed = await refreshAccessToken(user.refreshToken);
  const nextRefresh = refreshed.refresh_token || user.refreshToken;
  const nextExpires = new Date(Date.now() + refreshed.expires_in * 1000);

  await db.collection<StoredSpotifyUser>("users").updateOne(
    { spotifyUserId: userId },
    {
      $set: {
        accessToken: refreshed.access_token,
        refreshToken: nextRefresh,
        expiresAt: nextExpires,
      },
    }
  );
  return refreshed.access_token;
}

// MARK: - Spotify Web API helpers

interface SpotifyImageDTO {
  url: string;
}
interface SpotifySimpleArtistDTO {
  id?: string;
  name: string;
}
interface SpotifyArtistDTO {
  id: string;
  name: string;
  uri?: string;
  images?: SpotifyImageDTO[];
}
interface SpotifySimpleAlbumDTO {
  id: string;
  name: string;
  uri?: string;
  release_date?: string;
  images?: SpotifyImageDTO[];
  artists?: SpotifySimpleArtistDTO[];
}
interface SpotifyAlbumTrackDTO {
  id: string;
  track_number: number;
  name: string;
  duration_ms: number;
}
interface SpotifyFullAlbumDTO extends SpotifySimpleAlbumDTO {
  tracks?: { items: SpotifyAlbumTrackDTO[]; next?: string | null };
}
interface SpotifyTrackDTO {
  id: string;
  name: string;
  uri?: string;
  duration_ms?: number;
  artists?: SpotifySimpleArtistDTO[];
  album?: SpotifySimpleAlbumDTO;
}

function parseYear(releaseDate?: string): number {
  if (!releaseDate || releaseDate.length < 4) return 0;
  const parsed = Number.parseInt(releaseDate.slice(0, 4), 10);
  return Number.isFinite(parsed) ? parsed : 0;
}

function mapSimpleAlbum(dto: SpotifySimpleAlbumDTO): SpotifyCatalogItem {
  const artists = (dto.artists ?? []).map((a) => a.name).join(", ") || "Unknown Artist";
  return {
    id: dto.id,
    kind: "album",
    title: dto.name,
    artistName: artists,
    credits: dto.artists?.map(({ name, id }) => ({ name, id })),
    artistID: dto.artists?.[0]?.id ?? null,
    albumTitle: dto.name,
    albumID: dto.id,
    releaseDate: dto.release_date,
    releaseYear: parseYear(dto.release_date),
    durationSeconds: 0,
    artworkURL: dto.images?.[0]?.url ?? null,
    artworkSeed: dto.id,
    spotifyURI: dto.uri || `spotify:album:${dto.id}`,
    tracks: [],
  };
}

function mapFullAlbum(dto: SpotifyFullAlbumDTO): SpotifyCatalogItem {
  const base = mapSimpleAlbum(dto);
  const tracks: SpotifyTrackStub[] = (dto.tracks?.items ?? []).map((t) => ({
    id: t.id,
    number: t.track_number,
    title: t.name,
    durationSeconds: Math.floor((t.duration_ms ?? 0) / 1000),
  }));
  return { ...base, tracks };
}

function mapArtist(dto: SpotifyArtistDTO): SpotifyCatalogItem {
  return {
    id: dto.id,
    kind: "artist",
    title: dto.name,
    artistName: dto.name,
    artistID: dto.id,
    albumTitle: "",
    albumID: null,
    releaseYear: 0,
    durationSeconds: 0,
    artworkURL: dto.images?.[0]?.url ?? null,
    artworkSeed: dto.id,
    spotifyURI: dto.uri || `spotify:artist:${dto.id}`,
    tracks: [],
  };
}

function mapTrack(dto: SpotifyTrackDTO): SpotifyCatalogItem {
  const artists = (dto.artists ?? []).map((a) => a.name).join(", ") || "Unknown Artist";
  return {
    id: dto.id,
    kind: "song",
    title: dto.name,
    artistName: artists,
    credits: dto.artists?.map(({ name, id }) => ({ name, id })),
    artistID: dto.artists?.[0]?.id ?? null,
    albumTitle: dto.album?.name ?? "",
    albumID: dto.album?.id ?? null,
    releaseYear: parseYear(dto.album?.release_date),
    durationSeconds: Math.floor((dto.duration_ms ?? 0) / 1000),
    artworkURL: dto.album?.images?.[0]?.url ?? null,
    artworkSeed: dto.album?.id ?? dto.id,
    spotifyURI: dto.uri || `spotify:track:${dto.id}`,
    tracks: [],
  };
}

async function spotifyGet<T>(path: string, accessToken: string): Promise<T | null> {
  const res = await fetch(`${SPOTIFY_API}${path}`, {
    headers: { Authorization: `Bearer ${accessToken}` },
    cache: "no-store",
  });
  if (res.status === 204) return null;
  if (!res.ok) {
    const body = await res.text();
    throw new Error(`Spotify API error (${res.status}): ${body}`);
  }
  return (await res.json()) as T;
}

export async function fetchSpotifyProfile(accessToken: string): Promise<{
  id: string;
  displayName: string;
  avatarUrl: string | null;
}> {
  const dto = await spotifyGet<{ id: string; display_name?: string; images?: SpotifyImageDTO[] }>("/me", accessToken);
  if (!dto) throw new Error("Empty profile from Spotify");
  return {
    id: dto.id,
    displayName: dto.display_name || dto.id,
    avatarUrl: dto.images?.[0]?.url ?? null,
  };
}

export async function fetchNowPlayingOrRecent(accessToken: string): Promise<{
  item: SpotifyCatalogItem;
  isCurrentlyPlaying: boolean;
} | null> {
  const current = await spotifyGet<{ item?: SpotifyTrackDTO | null }>("/me/player/currently-playing", accessToken).catch(() => null);
  if (current?.item) {
    return { item: mapTrack(current.item), isCurrentlyPlaying: true };
  }

  const recent = await spotifyGet<{ items?: Array<{ track: SpotifyTrackDTO }> }>("/me/player/recently-played?limit=1", accessToken).catch(() => null);
  const first = recent?.items?.[0]?.track;
  if (first) {
    return { item: mapTrack(first), isCurrentlyPlaying: false };
  }
  return null;
}

export async function searchSpotify(query: string, accessToken: string): Promise<SpotifyCatalogItem[]> {
  const trimmed = query.trim();
  if (!trimmed) return [];
  const params = new URLSearchParams({
    q: trimmed,
    type: "album,artist,track",
    limit: "6",
  });
  const dto = await spotifyGet<{
    albums?: { items: SpotifySimpleAlbumDTO[] };
    artists?: { items: SpotifyArtistDTO[] };
    tracks?: { items: SpotifyTrackDTO[] };
  }>(`/search?${params.toString()}`, accessToken);

  if (!dto) return [];
  return [
    ...(dto.albums?.items ?? []).map(mapSimpleAlbum),
    ...(dto.tracks?.items ?? []).map(mapTrack),
    ...(dto.artists?.items ?? []).map(mapArtist),
  ];
}

export async function fetchSpotifyAlbum(id: string, accessToken: string): Promise<SpotifyCatalogItem> {
  const dto = await spotifyGet<SpotifyFullAlbumDTO>(`/albums/${encodeURIComponent(id)}`, accessToken);
  if (!dto) throw new Error("Album not found on Spotify");
  const tracks = dto.tracks;
  while (tracks?.next) {
    const page = await spotifyGet<NonNullable<SpotifyFullAlbumDTO["tracks"]>>(
      `/albums/${encodeURIComponent(id)}/tracks?limit=50&offset=${tracks.items.length}`,
      accessToken
    );
    if (!page?.items.length) throw new Error("Could not load all album tracks");
    tracks.items.push(...page.items);
    tracks.next = page.next;
  }
  return mapFullAlbum(dto);
}

export async function fetchSpotifyArtist(id: string, accessToken: string): Promise<SpotifyCatalogItem> {
  const dto = await spotifyGet<SpotifyArtistDTO>(`/artists/${encodeURIComponent(id)}`, accessToken);
  if (!dto) throw new Error("Artist not found on Spotify");
  return mapArtist(dto);
}

export async function fetchSpotifyTrackWithAlbum(id: string, accessToken: string): Promise<SpotifyCatalogItem> {
  const dto = await spotifyGet<SpotifyTrackDTO>(`/tracks/${encodeURIComponent(id)}`, accessToken);
  if (!dto) throw new Error("Track not found on Spotify");
  const item = mapTrack(dto);
  if (item.albumID) {
    try {
      const fullAlbum = await fetchSpotifyAlbum(item.albumID, accessToken);
      return {
        ...item,
        albumTitle: fullAlbum.title,
        releaseYear: fullAlbum.releaseYear,
        artworkURL: fullAlbum.artworkURL ?? item.artworkURL,
        artistID: item.artistID ?? fullAlbum.artistID,
        tracks: fullAlbum.tracks,
      };
    } catch {
      return item;
    }
  }
  return item;
}

// MARK: - Link parser + short-link resolver

export function parseSpotifyLink(raw: string): { kind: CrateItemKind; id: string } | null {
  const trimmed = raw.trim();
  const uriMatch = trimmed.match(/spotify:(album|track|artist):([A-Za-z0-9]+)/i);
  if (uriMatch) {
    const t = uriMatch[1].toLowerCase();
    return {
      kind: t === "track" ? "song" : (t as CrateItemKind),
      id: uriMatch[2],
    };
  }

  const urlMatch = trimmed.match(/https?:\/\/[^\s]+/i);
  const candidate = urlMatch ? urlMatch[0].replace(/[.,)>\]"']+$/, "") : trimmed;
  try {
    const u = new URL(candidate);
    const segments = u.pathname.split("/").filter(Boolean);
    for (let i = 0; i < segments.length - 1; i++) {
      const seg = segments[i].toLowerCase();
      const id = segments[i + 1];
      if (!id) continue;
      if (seg === "album") return { kind: "album", id };
      if (seg === "artist") return { kind: "artist", id };
      if (seg === "track") return { kind: "song", id };
    }
  } catch {
    return null;
  }
  return null;
}

export async function resolveAndFetchSpotifyLink(raw: string, accessToken: string): Promise<SpotifyCatalogItem> {
  let parsed = parseSpotifyLink(raw);
  if (!parsed) {
    const urlMatch = raw.match(/https?:\/\/[^\s]+/i);
    if (urlMatch && /spotify\.link|spoti\.fi/i.test(urlMatch[0])) {
      const res = await fetch(urlMatch[0], { redirect: "follow" });
      parsed = parseSpotifyLink(res.url);
    }
  }
  if (!parsed) {
    throw new Error("Couldn't recognize a Spotify album, artist, or song link.");
  }

  if (parsed.kind === "album") return fetchSpotifyAlbum(parsed.id, accessToken);
  if (parsed.kind === "artist") return fetchSpotifyArtist(parsed.id, accessToken);
  return fetchSpotifyTrackWithAlbum(parsed.id, accessToken);
}

export async function startSpotifyPlayback(
  spotifyURI: string,
  accessToken: string
): Promise<"started" | "noActiveDevice" | "premiumRequired"> {
  const payload = spotifyURI.includes(":track:")
    ? { uris: [spotifyURI] }
    : { context_uri: spotifyURI };

  const res = await fetch(`${SPOTIFY_API}/me/player/play`, {
    method: "PUT",
    headers: {
      Authorization: `Bearer ${accessToken}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify(payload),
  });

  if (res.ok) return "started";
  if (res.status === 404) return "noActiveDevice";
  if (res.status === 403) {
    const text = await res.text();
    if (/PREMIUM_REQUIRED/i.test(text)) return "premiumRequired";
  }
  return "noActiveDevice";
}

export function spotifyWebUrlForUri(uri?: string | null): string | null {
  if (!uri) return null;
  const parsed = parseSpotifyLink(uri);
  if (!parsed) return null;
  const segment = parsed.kind === "song" ? "track" : parsed.kind;
  return `https://open.spotify.com/${segment}/${parsed.id}`;
}

interface LibraryRow {
  id?: string;
  name?: string;
  owner?: { display_name?: string };
  images?: { url: string }[];
  album?: SpotifySimpleAlbumDTO;
  track?: SpotifyTrackDTO;
  item?: SpotifyTrackDTO;
}

export async function spotifyLibrary(token: string, kind: string, cursor: string, playlist: string, artistId = "", group = "album") {
  const offset = Number(cursor);
  const artist = kind === "artists";
  if (artist ? !/^[a-zA-Z0-9]{0,64}$/.test(cursor) : !Number.isSafeInteger(offset) || offset < 0)
    return Response.json({}, { status: 400 });
  const discography = kind === "releases";
  if (discography && (!/^[a-zA-Z0-9]{22}$/.test(artistId) ||
      !["album", "single", "compilation", "appears_on"].includes(group))) {
    return Response.json({}, { status: 400 });
  }
  const path = discography ? "/artists/" + artistId + "/albums"
    : kind === "albums" ? "/me/albums"
    : kind === "songs" ? "/me/tracks"
    : artist ? "/me/following"
    : kind === "playlists" ? "/me/playlists"
    : kind === "items" && /^[a-zA-Z0-9]{22}$/.test(playlist) ? "/playlists/" + playlist + "/items" : "";
  if (!path) return Response.json({}, { status: 400 });
  const query = new URLSearchParams({ limit: discography ? "10" : artist ? "50" : "30" });
  if (discography) query.set("include_groups", group);
  if (artist) {
    query.set("type", "artist");
    if (cursor) query.set("after", cursor);
  } else query.set("offset", String(offset));
  const res = await fetch(SPOTIFY_API + path + "?" + query, {
    headers: { Authorization: "Bearer " + token }, cache: "no-store",
  });
  if (!res.ok) return Response.json({}, { status: res.status });
  const body = await res.json();
  const page = artist ? body.artists : body;
  const items: SpotifyCatalogItem[] = [];
  const playlists: { id: string; title: string; owner: string; artworkURL?: string }[] = [];
  for (const row of page.items ?? []) {
    if (!row) continue;
    if (artist) {
      if (row.id) items.push(mapArtist(row));
      continue;
    }
    if (discography) {
      if (row.id) items.push(mapSimpleAlbum(row));
      continue;
    }
    const entry: LibraryRow = row;
    if (kind === "playlists") {
      if (entry.id) playlists.push({ id: entry.id, title: entry.name || "Untitled", artworkURL: entry.images?.[0]?.url, owner: entry.owner?.display_name || "" });
    } else if (kind === "albums") {
      if (entry.album?.id) items.push(mapSimpleAlbum(entry.album));
    } else {
      const track = row.item ?? row.track;
      if (track?.id && !track.is_local && (!track.type || track.type === "track")) items.push(mapTrack(track));
    }
  }
  const next = page.next ? (artist ? page.cursors?.after : String(offset + (page.limit || (discography ? 10 : 30)))) : null;
  return Response.json({ items, playlists, next: next || null }, { headers: { "Cache-Control": "private, no-store" } });
}
