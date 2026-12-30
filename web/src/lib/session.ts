import crypto from "crypto";
import { cookies } from "next/headers";
import type { SessionUser } from "./types";

const SESSION_COOKIE = "crate_session";
const OAUTH_STATE_COOKIE = "crate_oauth_state";
const SESSION_MAX_AGE_SECONDS = 60 * 60 * 24 * 30; // 30 days

function getSecret(): string {
  const secret = process.env.SESSION_SECRET || process.env.SPOTIFY_CLIENT_SECRET;
  if (!secret) {
    throw new Error("SESSION_SECRET environment variable is not set.");
  }
  return secret;
}

function sign(payloadBase64: string): string {
  return crypto
    .createHmac("sha256", getSecret())
    .update(payloadBase64)
    .digest("base64url");
}

export function encodeSessionToken(user: SessionUser): string {
  const payload = {
    ...user,
    exp: Math.floor(Date.now() / 1000) + SESSION_MAX_AGE_SECONDS,
  };
  const encoded = Buffer.from(JSON.stringify(payload), "utf8").toString("base64url");
  const sig = sign(encoded);
  return `${encoded}.${sig}`;
}

export function decodeSessionToken(token: string): SessionUser | null {
  try {
    const parts = token.split(".");
    if (parts.length !== 2) return null;
    const [encoded, sig] = parts;
    const expected = sign(encoded);
    const a = Buffer.from(sig);
    const b = Buffer.from(expected);
    if (a.length !== b.length || !crypto.timingSafeEqual(a, b)) return null;

    const parsed = JSON.parse(Buffer.from(encoded, "base64url").toString("utf8")) as SessionUser & { exp?: number };
    if (!parsed.userId || (parsed.exp && parsed.exp < Math.floor(Date.now() / 1000))) {
      return null;
    }
    return {
      userId: parsed.userId,
      displayName: parsed.displayName || parsed.userId,
      avatarUrl: parsed.avatarUrl ?? null,
    };
  } catch {
    return null;
  }
}

export async function getSessionUser(): Promise<SessionUser | null> {
  const store = await cookies();
  const raw = store.get(SESSION_COOKIE)?.value;
  if (!raw) return null;
  return decodeSessionToken(raw);
}

export async function setSessionCookie(user: SessionUser): Promise<void> {
  const store = await cookies();
  const token = encodeSessionToken(user);
  // Rotate on every login, including account switches.
  store.delete("crate_snapshot");
  store.set(SESSION_COOKIE, token, {
    httpOnly: true,
    secure: process.env.NODE_ENV === "production",
    sameSite: "lax",
    path: "/",
    maxAge: SESSION_MAX_AGE_SECONDS,
  });
}

export async function clearSessionCookie(): Promise<void> {
  const store = await cookies();
  store.delete(SESSION_COOKIE);
  store.delete("crate_snapshot");
}

export async function createOAuthStateCookie(): Promise<string> {
  const state = crypto.randomBytes(24).toString("base64url");
  const store = await cookies();
  store.set(OAUTH_STATE_COOKIE, state, {
    httpOnly: true,
    secure: process.env.NODE_ENV === "production",
    sameSite: "lax",
    path: "/",
    maxAge: 600,
  });
  return state;
}

export async function verifyAndConsumeOAuthState(incoming: string | null): Promise<boolean> {
  if (!incoming) return false;
  const store = await cookies();
  const saved = store.get(OAUTH_STATE_COOKIE)?.value;
  store.delete(OAUTH_STATE_COOKIE);
  if (!saved) return false;
  const a = Buffer.from(saved);
  const b = Buffer.from(incoming);
  return a.length === b.length && crypto.timingSafeEqual(a, b);
}

// A separate random key only unlocks local data. It never authenticates requests.
export async function snapshotKey() {
  const jar = await cookies();
  const session = jar.get(SESSION_COOKIE)?.value;
  if (!session || !decodeSessionToken(session)) return;
  const existing = jar.get("crate_snapshot")?.value;
  if (existing && /^[a-f0-9]{64}$/.test(existing)) return existing;
  const { exp } = JSON.parse(Buffer.from(session.split(".")[0], "base64url").toString("utf8"));
  if (!Number.isFinite(exp)) return;
  const key = crypto.randomBytes(32).toString("hex");
  jar.set("crate_snapshot", key, {
    sameSite: "strict", secure: process.env.NODE_ENV === "production",
    path: "/", expires: new Date(exp * 1000),
  });
  return key;
}
