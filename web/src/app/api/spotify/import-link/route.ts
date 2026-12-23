import { NextRequest, NextResponse } from "next/server";
import { getSessionUser } from "@/lib/session";
import { getValidSpotifyAccessToken, resolveAndFetchSpotifyLink } from "@/lib/spotify";

export async function POST(request: NextRequest) {
  const user = await getSessionUser();
  if (!user) return NextResponse.json({ error: "Unauthorized" }, { status: 401 });

  const body = (await request.json()) as { raw?: string };
  if (!body.raw?.trim()) {
    return NextResponse.json({ error: "Paste a Spotify link first." }, { status: 400 });
  }

  try {
    const token = await getValidSpotifyAccessToken(user.userId);
    const item = await resolveAndFetchSpotifyLink(body.raw, token);
    return NextResponse.json(item);
  } catch (err) {
    const msg = err instanceof Error ? err.message : "Could not import Spotify link.";
    return NextResponse.json({ error: msg }, { status: 400 });
  }
}
