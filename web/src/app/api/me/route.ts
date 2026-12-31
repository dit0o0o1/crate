import { readArchive } from "@/lib/archive";
import { NextRequest, NextResponse } from "next/server";
import { getDb, isMongoConfigured } from "@/lib/mongodb";
import { getSessionUser, snapshotKey } from "@/lib/session";
import { getRedirectUri, isSpotifyConfigured } from "@/lib/spotify";

export async function GET(request: NextRequest) {
  const start = performance.now();
  const user = await getSessionUser();
  const verified = performance.now();
  const [archive, preferences] = await Promise.all([
    user && request.nextUrl.searchParams.get("archive") === "1" ? readArchive(user.userId) : undefined,
    user ? getDb({ ensureIndexes: false }).then(db => db.collection("users").findOne(
      { spotifyUserId: user.userId }, { projection: { autoSaveArtists: 1 } }
    )) : undefined,
  ]);
  const cacheKey = archive ? await snapshotKey() : undefined;
  return NextResponse.json({
    autoSaveArtists: preferences?.autoSaveArtists === true,
    archive,
    cacheKey,
    authenticated: Boolean(user),
    user,
    configured: {
      mongo: isMongoConfigured(),
      spotify: isSpotifyConfigured(),
    },
    redirectUri: getRedirectUri(request.nextUrl.origin),
  }, {
    headers: {
      "Cache-Control": "private, no-store",
      "Server-Timing": `session;dur=${(verified - start).toFixed(1)}, archive;dur=${(performance.now() - verified).toFixed(1)}`,
    },
  });
}

export async function PATCH(request: NextRequest) {
  const user = await getSessionUser();
  if (!user) return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
  const body = await request.json().catch(() => null);
  if (typeof body?.autoSaveArtists !== "boolean") {
    return NextResponse.json({ error: "Expected a boolean" }, { status: 400 });
  }
  const db = await getDb();
  const result = await db.collection("users").updateOne(
    { spotifyUserId: user.userId }, { $set: { autoSaveArtists: body.autoSaveArtists } }
  );
  return NextResponse.json({ ok: !!result.matchedCount }, { status: result.matchedCount ? 200 : 404 });
}
