import { getDb } from "./mongodb";
import type { AlbumItem, ArtistItem, ShelfItem, SongItem } from "./types";

// Writes still initialize indexes. Opening an archive only needs a read connection.
export async function readArchive(userId: string) {
  const db = await getDb({ ensureIndexes: false });
  const [albums, artists, songs, shelves] = await Promise.all([
    db.collection<AlbumItem>("albums").find({ userId }, { projection: { _id: 0 } }).sort({ addedAt: -1 }).toArray(),
    db.collection<ArtistItem>("artists").find({ userId }, { projection: { _id: 0 } }).sort({ addedAt: -1 }).toArray(),
    db.collection<SongItem>("songs").find({ userId }, { projection: { _id: 0 } }).sort({ addedAt: -1 }).toArray(),
    db.collection<ShelfItem>("shelves").find({ userId }, { projection: { _id: 0 } }).sort({ sortOrder: 1 }).toArray(),
  ]);

  return { albums, artists, songs, shelves };
}
