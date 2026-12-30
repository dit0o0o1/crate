import { NextRequest, NextResponse } from "next/server";
import { getSessionUser } from "@/lib/session";
import { getValidSpotifyAccessToken, spotifyLibrary } from "@/lib/spotify";

export async function GET(request: NextRequest) {
  const user = await getSessionUser();
  if (!user) return NextResponse.json({ error: "Unauthorized" }, { status: 401 });

  const params = request.nextUrl.searchParams;
  try {
    const token = await getValidSpotifyAccessToken(user.userId);
    const kind = params.get("kind") || "";
    const cursor = params.get("cursor") || "";
    const first = await spotifyLibrary(token, kind, cursor, params.get("playlist") || "",
      params.get("artist") || "", params.get("group") || "album");
    // Return the first screen immediately. Reuse this session and token for subsequent pages.
    if (kind !== "artists" || !cursor || !first.ok) return first;
    const batch = await first.json();
    for (let i = 1; i < 4 && batch.next; i++) {
      const next = await spotifyLibrary(token, kind, batch.next, "");
      if (!next.ok) return next;
      const page = await next.json();
      batch.items.push(...page.items);
      batch.next = page.next;
    }
    return NextResponse.json(batch, { headers: { "Cache-Control": "private, no-store" } });
  } catch {
    return NextResponse.json({}, { status: 502 });
  }
}
