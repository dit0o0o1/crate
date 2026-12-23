import { NextRequest, NextResponse } from "next/server";
import { getSessionUser } from "@/lib/session";
import { getValidSpotifyAccessToken, spotifyWebUrlForUri, startSpotifyPlayback } from "@/lib/spotify";

export async function POST(request: NextRequest) {
  const user = await getSessionUser();
  if (!user) return NextResponse.json({ error: "Unauthorized" }, { status: 401 });

  const body = (await request.json()) as { spotifyURI?: string | null };
  if (!body.spotifyURI) {
    return NextResponse.json({ outcome: "noUri", webUrl: null });
  }

  try {
    const token = await getValidSpotifyAccessToken(user.userId);
    const outcome = await startSpotifyPlayback(body.spotifyURI, token);
    return NextResponse.json({
      outcome,
      webUrl: spotifyWebUrlForUri(body.spotifyURI),
    });
  } catch {
    return NextResponse.json({
      outcome: "noActiveDevice",
      webUrl: spotifyWebUrlForUri(body.spotifyURI),
    });
  }
}
