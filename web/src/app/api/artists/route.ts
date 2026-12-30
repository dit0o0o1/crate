import crypto from "crypto";
import { NextRequest, NextResponse } from "next/server";
import { getDb } from "@/lib/mongodb";
import { getSessionUser } from "@/lib/session";
import { fetchSpotifyArtist, getValidSpotifyAccessToken } from "@/lib/spotify";
import { normalizeTags, type ArtistItem } from "@/lib/types";

export async function POST(request: NextRequest) {
  const user = await getSessionUser();
  if (!user) return NextResponse.json({ error: "Unauthorized" }, { status: 401 });

  const body = (await request.json()) as {
    name?: string;
    imageURL?: string | null;
    artworkSeed?: string;
    spotifyID?: string | null;
    spotifyURI?: string | null;
    rating?: number;
    notes?: string;
    tags?: string[];
    onDeck?: boolean;
    discoveredAt?: string | null;
  };

  const name = (body.name || "").trim();
  if (!name) return NextResponse.json({ error: "Artist name is required." }, { status: 400 });

  let imageURL = body.imageURL ?? null;
  if (!imageURL && body.spotifyID) {
    try {
      const token = await getValidSpotifyAccessToken(user.userId);
      const artistData = await fetchSpotifyArtist(body.spotifyID, token);
      imageURL = artistData.artworkURL ?? null;
    } catch {
      // Portrait hydration is optional
    }
  }

  const now = new Date().toISOString();
  const entry: ArtistItem = {
    id: crypto.randomUUID(),
    userId: user.userId,
    name,
    imageURL,
    artworkSeed: body.artworkSeed || name,
    spotifyID: body.spotifyID ?? null,
    spotifyURI: body.spotifyURI ?? (body.spotifyID ? `spotify:artist:${body.spotifyID}` : null),
    rating: Math.min(5, Math.max(0, Math.round(Number(body.rating) || 0))),
    notes: (body.notes || "").trim(),
    tags: normalizeTags(body.tags || []),
    onDeck: body.onDeck === true,
    discoveredAt: body.discoveredAt || null,
    addedAt: now,
    updatedAt: now,
  };

  const db = await getDb();
  await db.collection<ArtistItem>("artists").insertOne(entry);
  return NextResponse.json(entry, { status: 201 });
}
