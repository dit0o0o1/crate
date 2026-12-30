import { Db, MongoClient } from "mongodb";

declare global {
  var _crateMongoClientPromise: Promise<MongoClient> | undefined;
  var _crateMongoIndexesReady: boolean | undefined;
}

export function isMongoConfigured(): boolean {
  return Boolean(process.env.MONGODB_URI && process.env.MONGODB_URI.trim().length > 0);
}

export async function getDb({ ensureIndexes = true } = {}): Promise<Db> {
  const uri = process.env.MONGODB_URI;
  if (!uri) {
    throw new Error("MONGODB_URI environment variable is not set.");
  }

  if (!globalThis._crateMongoClientPromise) {
    const client = new MongoClient(uri, {
      maxPoolSize: 10,
      serverSelectionTimeoutMS: 8000,
    });
    globalThis._crateMongoClientPromise = client.connect().catch(error => {
      globalThis._crateMongoClientPromise = undefined;
      throw error;
    });
  }

  const client = await globalThis._crateMongoClientPromise;
  const dbName = process.env.MONGODB_DB || "crate";
  const db = client.db(dbName);

  if (ensureIndexes && !globalThis._crateMongoIndexesReady) {
    globalThis._crateMongoIndexesReady = true;
    await Promise.all([
      db.collection("users").createIndex({ spotifyUserId: 1 }, { unique: true }),
      db.collection("albums").createIndex({ userId: 1, id: 1 }, { unique: true }),
      db.collection("albums").createIndex({ userId: 1, addedAt: -1 }),
      db.collection("artists").createIndex({ userId: 1, id: 1 }, { unique: true }),
      db.collection("songs").createIndex({ userId: 1, id: 1 }, { unique: true }),
      db.collection("shelves").createIndex({ userId: 1, id: 1 }, { unique: true }),
    ]).catch(() => {
      // Ignore concurrent index creation errors on cold starts
    });
  }

  return db;
}
