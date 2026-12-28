import { NextRequest, NextResponse } from "next/server";
import { getSessionUser } from "@/lib/session";
import { getValidSpotifyAccessToken, spotifyLibrary } from "@/lib/spotify";

export async function GET(request: NextRequest) {
  const user = await getSessionUser();
  if (!user) return NextResponse.json({ error: "Unauthorized" }, { status: 401 });

  const params = request.nextUrl.searchParams;
  try {
    const token = await getValidSpotifyAccessToken(user.userId);
    return await spotifyLibrary(token, params.get("kind") || "", params.get("cursor") || "", params.get("playlist") || "",
      params.get("artist") || "", params.get("group") || "album");
  } catch {
    return NextResponse.json({}, { status: 502 });
  }
}
