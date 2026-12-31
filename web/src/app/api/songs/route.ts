import { afterMusicSave } from "@/lib/artistSaving";
import type { ArtistCredit } from "@/lib/types";
import crypto from "crypto";
import { NextRequest, NextResponse } from "next/server";
import { getDb } from "@/lib/mongodb";
import { getSessionUser } from "@/lib/session";
import { normalizeTags, type SongItem } from "@/lib/types";

export async function POST(request: NextRequest) {
  const user = await getSessionUser();
  if (!user) return NextResponse.json({ error: "Unauthorized" }, { status: 401 });

  const body = (await request.json()) as {
    title?: string;
    artistName?: string;
    credits?: ArtistCredit[];
    albumTitle?: string;
    releaseYear?: number;
    durationSeconds?: number;
    artworkURL?: string | null;
    artworkSeed?: string;
    spotifyID?: string | null;
    spotifyURI?: string | null;
    rating?: number;
    notes?: string;
    tags?: string[];
    onDeck?: boolean;
    discoveredAt?: string | null;
  };

  const title = (body.title || "").trim();
  const artistName = (body.artistName || "").trim();
  if (!title || !artistName) {
    return NextResponse.json({ error: "Song title and artist are required." }, { status: 400 });
  }

  const now = new Date().toISOString();
  const entry: SongItem = {
    id: crypto.randomUUID(),
    userId: user.userId,
    title,
    artistName,
    albumTitle: (body.albumTitle || "").trim(),
    releaseYear: Number(body.releaseYear) || 0,
    durationSeconds: Number(body.durationSeconds) || 0,
    artworkURL: body.artworkURL ?? null,
    artworkSeed: body.artworkSeed || `${body.albumTitle || title}-${artistName}`,
    spotifyID: body.spotifyID ?? null,
    spotifyURI: body.spotifyURI ?? (body.spotifyID ? `spotify:track:${body.spotifyID}` : null),
    rating: Math.min(5, Math.max(0, Math.round(Number(body.rating) || 0))),
    isFavorite: true,
    notes: (body.notes || "").trim(),
    tags: normalizeTags(body.tags || []),
    onDeck: body.onDeck === true,
    discoveredAt: body.discoveredAt || null,
    addedAt: now,
    updatedAt: now,
  };

  const db = await getDb();
  await db.collection<SongItem>("songs").insertOne(entry);
  const artistResult = await afterMusicSave(db, user.userId, entry.artistName, !!entry.onDeck, body.credits);
  return NextResponse.json({ ...entry, artistResult }, { status: 201 });
}
