import { readArchive } from "@/lib/archive";
import { NextRequest, NextResponse } from "next/server";
import { isMongoConfigured } from "@/lib/mongodb";
import { getSessionUser, snapshotKey } from "@/lib/session";
import { getRedirectUri, isSpotifyConfigured } from "@/lib/spotify";

export async function GET(request: NextRequest) {
  const start = performance.now();
  const user = await getSessionUser();
  const verified = performance.now();
  const archive = user && request.nextUrl.searchParams.get("archive") === "1"
    ? await readArchive(user.userId) : undefined;
  const cacheKey = archive ? await snapshotKey() : undefined;
  return NextResponse.json({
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
