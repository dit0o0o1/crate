import { NextRequest, NextResponse } from "next/server";
import { createOAuthStateCookie } from "@/lib/session";
import { buildAuthorizeUrl, isSpotifyConfigured } from "@/lib/spotify";
import { isMongoConfigured } from "@/lib/mongodb";

export async function GET(request: NextRequest) {
  if (!isSpotifyConfigured() || !isMongoConfigured()) {
    return NextResponse.redirect(new URL("/?authError=not_configured", request.url));
  }
  const state = await createOAuthStateCookie();
  const origin = request.nextUrl.origin;
  const authorizeUrl = buildAuthorizeUrl(origin, state);
  return NextResponse.redirect(authorizeUrl);
}
