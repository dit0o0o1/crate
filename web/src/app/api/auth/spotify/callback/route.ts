import { NextRequest, NextResponse } from "next/server";
import { setSessionCookie, verifyAndConsumeOAuthState } from "@/lib/session";
import { exchangeCodeForTokens, fetchSpotifyProfile, upsertSpotifyUser } from "@/lib/spotify";

export async function GET(request: NextRequest) {
  const { searchParams, origin } = request.nextUrl;
  const error = searchParams.get("error");
  if (error) {
    return NextResponse.redirect(new URL(`/?authError=${encodeURIComponent(error)}`, origin));
  }

  const code = searchParams.get("code");
  const state = searchParams.get("state");
  const stateOk = await verifyAndConsumeOAuthState(state);
  if (!code || !stateOk) {
    return NextResponse.redirect(new URL("/?authError=invalid_state", origin));
  }

  try {
    const tokens = await exchangeCodeForTokens(code, origin);
    const profile = await fetchSpotifyProfile(tokens.access_token);
    await upsertSpotifyUser({
      id: profile.id,
      displayName: profile.displayName,
      avatarUrl: profile.avatarUrl,
      accessToken: tokens.access_token,
      refreshToken: tokens.refresh_token || "",
      expiresIn: tokens.expires_in,
    });
    await setSessionCookie({
      userId: profile.id,
      displayName: profile.displayName,
      avatarUrl: profile.avatarUrl,
    });
    return NextResponse.redirect(new URL("/", origin));
  } catch (err) {
    const msg = err instanceof Error ? err.message : "oauth_failed";
    return NextResponse.redirect(new URL(`/?authError=${encodeURIComponent(msg.slice(0, 120))}`, origin));
  }
}
