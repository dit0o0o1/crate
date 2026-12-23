import { NextRequest, NextResponse } from "next/server";
import { isMongoConfigured } from "@/lib/mongodb";
import { getSessionUser } from "@/lib/session";
import { getRedirectUri, isSpotifyConfigured } from "@/lib/spotify";

export async function GET(request: NextRequest) {
  const user = await getSessionUser();
  return NextResponse.json({
    authenticated: Boolean(user),
    user,
    configured: {
      mongo: isMongoConfigured(),
      spotify: isSpotifyConfigured(),
    },
    redirectUri: getRedirectUri(request.nextUrl.origin),
  });
}
