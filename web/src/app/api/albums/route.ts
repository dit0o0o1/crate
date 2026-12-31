import { afterMusicSave } from "@/lib/artistSaving";
import type { ArtistCredit } from "@/lib/types";
import crypto from "crypto";
import { NextRequest, NextResponse } from "next/server";
import { getDb } from "@/lib/mongodb";
import { getSessionUser } from "@/lib/session";
import { normalizeTags, type AlbumItem, type ShelfItem, type SpotifyTrackStub } from "@/lib/types";

export async function POST(request: NextRequest) {
  const user = await getSessionUser();
  if (!user) return NextResponse.json({ error: "Unauthorized" }, { status: 401 });

  const body = (await request.json()) as {
    title?: string;
    artistName?: string;
    credits?: ArtistCredit[];
    releaseYear?: number;
    artworkURL?: string | null;
    artworkSeed?: string;
    spotifyID?: string | null;
    spotifyURI?: string | null;
    rating?: number;
    notes?: string;
    tags?: string[];
    onDeck?: boolean;
    discoveredAt?: string | null;
    shelfIds?: string[];
    tracks?: SpotifyTrackStub[];
  };

  const title = (body.title || "").trim();
  const artistName = (body.artistName || "").trim();
  if (!title || !artistName) {
    return NextResponse.json({ error: "Album title and artist are required." }, { status: 400 });
  }

  const db = await getDb();
  const highest = await db
    .collection<AlbumItem>("albums")
    .find({ userId: user.userId })
    .sort({ catalogNumber: -1 })
    .limit(1)
    .toArray();
  const nextCatalog = (highest[0]?.catalogNumber ?? 0) + 1;

  const now = new Date().toISOString();
  const album: AlbumItem = {
    id: crypto.randomUUID(),
    userId: user.userId,
    catalogNumber: nextCatalog,
    title,
    artistName,
    releaseYear: Number(body.releaseYear) || 0,
    artworkURL: body.artworkURL ?? null,
    artworkSeed: body.artworkSeed || `${title}-${artistName}`,
    spotifyID: body.spotifyID ?? null,
    spotifyURI: body.spotifyURI ?? null,
    rating: Math.min(5, Math.max(0, Math.round(Number(body.rating) || 0))),
    notes: (body.notes || "").trim(),
    tags: normalizeTags(body.tags || []),
    onDeck: body.onDeck === true,
    discoveredAt: body.discoveredAt || null,
    addedAt: now,
    updatedAt: now,
    tracks: (body.tracks || []).map((t) => ({
      id: crypto.randomUUID(),
      number: t.number,
      title: t.title,
      durationSeconds: t.durationSeconds,
      isFavorite: false,
      spotifyID: t.id || null,
      spotifyURI: t.id ? `spotify:track:${t.id}` : null,
    })),
  };

  await db.collection<AlbumItem>("albums").insertOne(album);

  const shelfIds = Array.isArray(body.shelfIds) ? body.shelfIds : [];
  if (shelfIds.length > 0) {
    await db.collection<ShelfItem>("shelves").updateMany(
      { userId: user.userId, id: { $in: shelfIds } },
      { $addToSet: { albumIds: album.id }, $set: { updatedAt: now } }
    );
  }

  const artistResult = await afterMusicSave(db, user.userId, album.artistName, !!album.onDeck, body.credits);
  return NextResponse.json({ ...album, artistResult }, { status: 201 });
}
