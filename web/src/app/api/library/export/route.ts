import { NextResponse } from "next/server";
import { getDb } from "@/lib/mongodb";
import { getSessionUser } from "@/lib/session";
import type { AlbumItem, ArtistItem, ShelfItem, SongItem } from "@/lib/types";

export async function GET() {
  const user = await getSessionUser();
  if (!user) return NextResponse.json({ error: "Unauthorized" }, { status: 401 });

  const db = await getDb();
  const [albums, artists, songs, shelves] = await Promise.all([
    db.collection<AlbumItem>("albums").find({ userId: user.userId }, { projection: { _id: 0 } }).sort({ catalogNumber: 1 }).toArray(),
    db.collection<ArtistItem>("artists").find({ userId: user.userId }, { projection: { _id: 0 } }).sort({ name: 1 }).toArray(),
    db.collection<SongItem>("songs").find({ userId: user.userId }, { projection: { _id: 0 } }).sort({ addedAt: -1 }).toArray(),
    db.collection<ShelfItem>("shelves").find({ userId: user.userId }, { projection: { _id: 0 } }).sort({ sortOrder: 1 }).toArray(),
  ]);

  const snapshot = {
    schemaVersion: 1,
    exportedAt: new Date().toISOString(),
    albums,
    artists,
    songs,
    shelves,
  };

  return new NextResponse(JSON.stringify(snapshot, null, 2), {
    headers: {
      "Content-Type": "application/json",
      "Content-Disposition": 'attachment; filename="Crate-Library.json"',
    },
  });
}
