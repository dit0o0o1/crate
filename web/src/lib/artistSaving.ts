import crypto from "crypto";
import type { Db } from "mongodb";
import type { ArtistCredit, ArtistItem, ArtistSaveResult } from "./types";

// Called only after the album or song has been saved.
export async function afterMusicSave(db: Db, userId: string, artistName: string,
  onDeck: boolean, credits?: ArtistCredit[]): Promise<ArtistSaveResult> {
  const addedArtists: ArtistItem[] = [];
  try {
    const previous = await db.collection("users").findOneAndUpdate(
      { spotifyUserId: userId },
      { $set: { artistTipSeen: true } },
      { returnDocument: "before", projection: { artistTipSeen: 1, autoSaveArtists: 1 } }
    );
    if (!previous) return {};
    if (previous.autoSaveArtists !== true) return { showArtistTip: !previous.artistTipSeen };

    const artists = db.collection<ArtistItem>("artists");
    const list = Array.isArray(credits) && credits.length && credits.map(c => c.name).join(", ") === artistName
      ? credits : [{ name: artistName, id: null }];
    for (const credit of list) {
      const name = credit.name.trim();
      if (!name || name === "Unknown Artist") continue;
      const spotifyID = typeof credit.id === "string" && /^[A-Za-z0-9]+$/.test(credit.id) ? credit.id : null;
      const now = new Date().toISOString();
      const artist: ArtistItem = {
        id: crypto.randomUUID(), userId, onDeck, name, spotifyID,
        spotifyURI: spotifyID ? "spotify:artist:" + spotifyID : null,
        artworkSeed: spotifyID || name, rating: 0, tags: [], notes: "",
        discoveredAt: null, addedAt: now, updatedAt: now,
      };
      const byName = { name: new RegExp("^" + name.replace(/[.*+?^${}()|[\]\\]/g, "\\      const result = await artists.updateOne({") + "$", "i") };
      const result = await artists.updateOne({
        userId, onDeck: onDeck ? true : { $ne: true },
        $or: spotifyID ? [{ spotifyID }, byName] : [byName],
      }, { $setOnInsert: artist }, { upsert: true });
      if (result.upsertedCount) addedArtists.push(artist);
    }
    return { addedArtists };
  } catch {
    // Never invite a duplicate save when only the artist step failed.
    return { addedArtists, artistSaveFailed: true };
  }
}
