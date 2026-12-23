import { NextResponse } from "next/server";
import { getSessionUser } from "@/lib/session";
import { fetchNowPlayingOrRecent, getValidSpotifyAccessToken } from "@/lib/spotify";

export async function GET() {
  const user = await getSessionUser();
  if (!user) return NextResponse.json({ error: "Unauthorized" }, { status: 401 });

  try {
    const token = await getValidSpotifyAccessToken(user.userId);
    const result = await fetchNowPlayingOrRecent(token);
    return NextResponse.json(result ?? { item: null, isCurrentlyPlaying: false });
  } catch (err) {
    const msg = err instanceof Error ? err.message : "Failed to load now playing";
    return NextResponse.json({ error: msg }, { status: 502 });
  }
}
