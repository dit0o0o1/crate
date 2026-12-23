import { NextRequest, NextResponse } from "next/server";
import { getSessionUser } from "@/lib/session";
import {
  fetchSpotifyAlbum,
  fetchSpotifyArtist,
  fetchSpotifyTrackWithAlbum,
  getValidSpotifyAccessToken,
} from "@/lib/spotify";

export async function GET(request: NextRequest) {
  const user = await getSessionUser();
  if (!user) return NextResponse.json({ error: "Unauthorized" }, { status: 401 });

  const kind = request.nextUrl.searchParams.get("kind");
  const id = request.nextUrl.searchParams.get("id");
  if (!kind || !id) {
    return NextResponse.json({ error: "Missing kind or id" }, { status: 400 });
  }

  try {
    const token = await getValidSpotifyAccessToken(user.userId);
    if (kind === "album") {
      return NextResponse.json(await fetchSpotifyAlbum(id, token));
    }
    if (kind === "artist") {
      return NextResponse.json(await fetchSpotifyArtist(id, token));
    }
    return NextResponse.json(await fetchSpotifyTrackWithAlbum(id, token));
  } catch (err) {
    const msg = err instanceof Error ? err.message : "Hydration failed";
    return NextResponse.json({ error: msg }, { status: 502 });
  }
}
