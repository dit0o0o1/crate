import { NextRequest, NextResponse } from "next/server";
import { getDb } from "@/lib/mongodb";
import { getSessionUser } from "@/lib/session";
import type { ShelfItem } from "@/lib/types";

export async function PATCH(
  request: NextRequest,
  context: { params: Promise<{ id: string }> }
) {
  const user = await getSessionUser();
  if (!user) return NextResponse.json({ error: "Unauthorized" }, { status: 401 });

  const { id } = await context.params;
  const body = (await request.json()) as Partial<ShelfItem>;
  const update: Partial<ShelfItem> = { updatedAt: new Date().toISOString() };

  if (typeof body.name === "string") update.name = body.name.trim();
  if (typeof body.moodTag === "string") update.moodTag = body.moodTag.trim();
  if (typeof body.summary === "string") update.summary = body.summary.trim();
  if (Array.isArray(body.albumIds)) update.albumIds = body.albumIds;

  const db = await getDb();
  const updated = await db
    .collection<ShelfItem>("shelves")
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
  await db.collection<ShelfItem>("shelves").deleteOne({ userId: user.userId, id });
  return NextResponse.json({ ok: true });
}
