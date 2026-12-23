import { NextResponse } from "next/server";
import { getDb } from "@/lib/mongodb";
import { getSessionUser } from "@/lib/session";
import type { AlbumItem, ArtistItem, ShelfItem, SongItem } from "@/lib/types";

export async function GET() {
  const user = await getSessionUser();
  if (!user) return NextResponse.json({ error: "Unauthorized" }, { status: 401 });

  const db = await getDb();
  const [albums, artists, songs, shelves] = await Promise.all([
    db.collection<AlbumItem>("albums").find({ userId: user.userId }, { projection: { _id: 0 } }).sort({ addedAt: -1 }).toArray(),
    db.collection<ArtistItem>("artists").find({ userId: user.userId }, { projection: { _id: 0 } }).sort({ addedAt: -1 }).toArray(),
    db.collection<SongItem>("songs").find({ userId: user.userId }, { projection: { _id: 0 } }).sort({ addedAt: -1 }).toArray(),
    db.collection<ShelfItem>("shelves").find({ userId: user.userId }, { projection: { _id: 0 } }).sort({ sortOrder: 1 }).toArray(),
  ]);

  return NextResponse.json({ albums, artists, songs, shelves });
}

export async function DELETE() {
  const user = await getSessionUser();
  if (!user) return NextResponse.json({ error: "Unauthorized" }, { status: 401 });

  const db = await getDb();
  await Promise.all([
    db.collection("albums").deleteMany({ userId: user.userId }),
    db.collection("artists").deleteMany({ userId: user.userId }),
    db.collection("songs").deleteMany({ userId: user.userId }),
    db.collection("shelves").deleteMany({ userId: user.userId }),
  ]);

  return NextResponse.json({ ok: true });
}
