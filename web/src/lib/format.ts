import type { AddItemDraft, SpotifyCatalogItem } from "./types";

export function stableHash(str: string): number {
  let h = 5381;
  for (let i = 0; i < str.length; i++) {
    h = ((h << 5) + h + str.charCodeAt(i)) & 0x7fffffff;
  }
  return h;
}

export interface ArtworkPalette {
  bg: string;
  secondary: string;
  accent: string;
  ink: string;
  style: number;
}

const PALETTES: ArtworkPalette[] = [
  { bg: "#1B232B", secondary: "#433528", accent: "#E29B47", ink: "#F5EFE2", style: 0 },
  { bg: "#EFE6D5", secondary: "#C65B3A", accent: "#2A2622", ink: "#1F1B16", style: 1 },
  { bg: "#B8C7CC", secondary: "#7A8C87", accent: "#E7DFD2", ink: "#243133", style: 2 },
  { bg: "#2B2118", secondary: "#A86E3B", accent: "#E8BE7D", ink: "#F7EFE1", style: 3 },
  { bg: "#23344F", secondary: "#A25236", accent: "#D7A455", ink: "#F5EFE6", style: 4 },
  { bg: "#3A3F32", secondary: "#7B7D65", accent: "#E5D9BE", ink: "#F4EFE6", style: 5 },
  { bg: "#E8DEC9", secondary: "#B8A68C", accent: "#2D2926", ink: "#241F1B", style: 6 },
  { bg: "#3D1E24", secondary: "#76343B", accent: "#DEB071", ink: "#F6EDE2", style: 7 },
];

export function paletteForSeed(seed: string): ArtworkPalette {
  return PALETTES[stableHash(seed || "crate") % PALETTES.length];
}

export function formatCatalog(num: number): string {
  return `No. ${String(num).padStart(3, "0")}`;
}

export function formatDuration(seconds: number): string {
  const mins = Math.floor(seconds / 60);
  const secs = seconds % 60;
  return `${mins}:${String(secs).padStart(2, "0")}`;
}

export function formatTotalMinutes(seconds: number): string {
  return `${Math.round(seconds / 60)} min`;
}

export function formatShortDate(iso: string): string {
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return "";
  return d.toLocaleDateString("en-US", { month: "short", day: "numeric", year: "numeric" });
}

export function formatMonthYear(iso: string, timeZone?: string): string {
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return "";
  return d.toLocaleDateString("en-US", { month: "long", year: "numeric", timeZone });
}

export function formatStampDate(iso: string): string {
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return "00·00·00";
  const dd = String(d.getUTCDate()).padStart(2, "0");
  const mm = String(d.getUTCMonth() + 1).padStart(2, "0");
  const yy = String(d.getUTCFullYear()).slice(-2);
  return `${dd}·${mm}·${yy}`;
}

export function discoveryDate(value: string): string | null {
  return value ? new Date(`${value}T12:00:00Z`).toISOString() : null;
}

export function toDateInputValue(iso?: string | null): string {
  if (!iso) return "";
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return "";
  return d.toISOString().slice(0, 10);
}

export function draftFromSpotify(item: SpotifyCatalogItem, sourceLabel: string): AddItemDraft {
  return {
    sourceLabel,
    initialKind: item.kind,
    albumTitle: item.kind === "album" ? item.title : item.albumTitle,
    artistName: item.artistName,
    credits: item.credits,
    songTitle: item.kind === "song" ? item.title : "",
    releaseYear: item.releaseYear,
    durationSeconds: item.durationSeconds,
    artworkURL: item.artworkURL ?? null,
    artistImageURL: item.kind === "artist" ? (item.artworkURL ?? null) : null,
    artworkSeed: item.artworkSeed,
    spotifyID: item.id,
    spotifyAlbumID: item.albumID ?? (item.kind === "album" ? item.id : null),
    spotifyArtistID: item.artistID ?? (item.kind === "artist" ? item.id : null),
    spotifyURI: item.spotifyURI,
    tracks: item.tracks,
  };
}

export function blankDraft(kind: "album" | "artist" | "song" = "album"): AddItemDraft {
  return {
    sourceLabel: "Manual entry",
    initialKind: kind,
    albumTitle: "",
    artistName: "",
    songTitle: "",
    releaseYear: new Date().getFullYear(),
    durationSeconds: 0,
    artworkURL: null,
    artistImageURL: null,
    artworkSeed: `${Date.now()}`,
    spotifyID: null,
    spotifyAlbumID: null,
    spotifyArtistID: null,
    spotifyURI: null,
    tracks: [],
  };
}
