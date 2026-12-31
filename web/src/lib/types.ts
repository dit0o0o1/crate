export const CLEAR_LIBRARY_PHRASE = "DELETE MY CRATE";

export type CrateItemKind = "album" | "artist" | "song";

export interface TrackItem {
  id: string;
  number: number;
  title: string;
  durationSeconds: number;
  isFavorite: boolean;
  spotifyID?: string | null;
  spotifyURI?: string | null;
}

export interface AlbumItem {
  onDeck?: boolean;
  id: string;
  userId: string;
  catalogNumber: number;
  title: string;
  artistName: string;
  releaseYear: number;
  artworkURL?: string | null;
  artworkSeed: string;
  spotifyID?: string | null;
  spotifyURI?: string | null;
  rating: number; // Whole stars only: 0 = unrated, 1..5
  notes: string;
  tags: string[];
  discoveredAt: string | null; // ISO 8601
  addedAt: string; // ISO 8601
  updatedAt: string; // ISO 8601
  tracks: TrackItem[];
}

export interface ArtistItem {
  onDeck?: boolean;
  id: string;
  userId: string;
  name: string;
  imageURL?: string | null;
  artworkSeed: string;
  spotifyID?: string | null;
  spotifyURI?: string | null;
  rating: number;
  notes: string;
  tags: string[];
  discoveredAt: string | null;
  addedAt: string;
  updatedAt: string;
}

export interface SongItem {
  onDeck?: boolean;
  id: string;
  userId: string;
  title: string;
  artistName: string;
  albumTitle: string;
  releaseYear: number;
  durationSeconds: number;
  artworkURL?: string | null;
  artworkSeed: string;
  spotifyID?: string | null;
  spotifyURI?: string | null;
  rating: number;
  isFavorite: boolean;
  notes: string;
  tags: string[];
  discoveredAt: string | null;
  addedAt: string;
  updatedAt: string;
}

export interface ShelfItem {
  id: string;
  userId: string;
  name: string;
  moodTag: string;
  summary: string;
  sortOrder: number;
  albumIds: string[];
  createdAt: string;
  updatedAt: string;
}

export interface LibraryPayload {
  albums: AlbumItem[];
  artists: ArtistItem[];
  songs: SongItem[];
  shelves: ShelfItem[];
}

export interface SpotifyTrackStub {
  id: string;
  number: number;
  title: string;
  durationSeconds: number;
}

export type ArtistCredit = { name: string; id?: string | null };
export type ArtistSaveResult = {
  showArtistTip?: boolean;
  addedArtists?: ArtistItem[];
  artistSaveFailed?: boolean;
};

export interface SpotifyCatalogItem {
  credits?: ArtistCredit[];
  releaseDate?: string;
  id: string;
  kind: CrateItemKind;
  title: string;
  artistName: string;
  artistID?: string | null;
  albumTitle: string;
  albumID?: string | null;
  releaseYear: number;
  durationSeconds: number;
  artworkURL?: string | null;
  artworkSeed: string;
  spotifyURI: string;
  tracks: SpotifyTrackStub[];
}

export interface AddItemDraft {
  credits?: ArtistCredit[];
  sourceLabel: string;
  initialKind: CrateItemKind;
  albumTitle: string;
  artistName: string;
  songTitle: string;
  releaseYear: number;
  durationSeconds: number;
  artworkURL?: string | null;
  artistImageURL?: string | null;
  artworkSeed: string;
  spotifyID?: string | null;
  spotifyAlbumID?: string | null;
  spotifyArtistID?: string | null;
  spotifyURI?: string | null;
  tracks: SpotifyTrackStub[];
}

export interface SessionUser {
  userId: string;
  displayName: string;
  avatarUrl?: string | null;
}

export function normalizeTags(raw: string[]): string[] {
  const seen = new Set<string>();
  const out: string[] = [];
  for (const tag of raw) {
    const clean = tag.trim().toLowerCase();
    if (!clean || seen.has(clean)) continue;
    seen.add(clean);
    out.push(clean);
  }
  return out;
}
