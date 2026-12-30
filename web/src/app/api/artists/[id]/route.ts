import { NextRequest, NextResponse } from "next/server";
import { getDb } from "@/lib/mongodb";
import { getSessionUser } from "@/lib/session";
import { normalizeTags, type ArtistItem } from "@/lib/types";

export async function PATCH(
  request: NextRequest,
  context: { params: Promise<{ id: string }> }
) {
  const user = await getSessionUser();
  if (!user) return NextResponse.json({ error: "Unauthorized" }, { status: 401 });

  const { id } = await context.params;
  const body = (await request.json()) as Partial<ArtistItem>;
  const update: Partial<ArtistItem> = { updatedAt: new Date().toISOString() };

  if (typeof body.name === "string") update.name = body.name.trim();
  if (typeof body.rating === "number") update.rating = Math.min(5, Math.max(0, Math.round(body.rating)));
  if (typeof body.onDeck === "boolean") update.onDeck = body.onDeck;
  if (typeof body.notes === "string") update.notes = body.notes.trim();
  if (Array.isArray(body.tags)) update.tags = normalizeTags(body.tags);
  if (body.discoveredAt === null || typeof body.discoveredAt === "string") {
    update.discoveredAt = body.discoveredAt || null;
  }

  const db = await getDb();
  const updated = await db
    .collection<ArtistItem>("artists")
    .findOneAndUpdate(
      { userId: user.userId, id },
      { $set: update },
      { returnDocument: "after", projection: { _id: 0 } }
    );

  if (!updated) return NextResponse.json({ error: "Not found" }, { status: 404 });
  return NextResponse.json(updated);
}

export async function DELETE(
  _request: NextRequest,
  context: { params: Promise<{ id: string }> }
) {
  const user = await getSessionUser();
  if (!user) return NextResponse.json({ error: "Unauthorized" }, { status: 401 });

  const { id } = await context.params;
  const db = await getDb();
  await db.collection<ArtistItem>("artists").deleteOne({ userId: user.userId, id });
  return NextResponse.json({ ok: true });
}
