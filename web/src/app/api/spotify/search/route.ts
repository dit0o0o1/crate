import { NextRequest, NextResponse } from "next/server";
import { getSessionUser } from "@/lib/session";
import { getValidSpotifyAccessToken, searchSpotify } from "@/lib/spotify";

export async function GET(request: NextRequest) {
  const user = await getSessionUser();
  if (!user) return NextResponse.json({ error: "Unauthorized" }, { status: 401 });

  const q = request.nextUrl.searchParams.get("q") || "";
  if (!q.trim()) return NextResponse.json({ items: [] });

  try {
    const token = await getValidSpotifyAccessToken(user.userId);
    const items = await searchSpotify(q, token);
    return NextResponse.json({ items });
  } catch (err) {
    const msg = err instanceof Error ? err.message : "Search failed";
    return NextResponse.json({ error: msg }, { status: 502 });
  }
}
