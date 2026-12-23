import crypto from "crypto";
import { NextRequest, NextResponse } from "next/server";
import { getDb } from "@/lib/mongodb";
import { getSessionUser } from "@/lib/session";
import type { ShelfItem } from "@/lib/types";

export async function POST(request: NextRequest) {
  const user = await getSessionUser();
  if (!user) return NextResponse.json({ error: "Unauthorized" }, { status: 401 });

  const body = (await request.json()) as {
    name?: string;
    moodTag?: string;
    summary?: string;
    albumIds?: string[];
  };

  const name = (body.name || "").trim();
  if (!name) return NextResponse.json({ error: "Shelf name is required." }, { status: 400 });

  const db = await getDb();
  const existing = await db
    .collection<ShelfItem>("shelves")
    .find({ userId: user.userId })
    .sort({ sortOrder: -1 })
    .limit(1)
    .toArray();
  const nextOrder = (existing[0]?.sortOrder ?? -1) + 1;

  const now = new Date().toISOString();
  const shelf: ShelfItem = {
    id: crypto.randomUUID(),
    userId: user.userId,
    name,
    moodTag: (body.moodTag || "").trim(),
    summary: (body.summary || "").trim(),
    sortOrder: nextOrder,
    albumIds: Array.isArray(body.albumIds) ? body.albumIds : [],
    createdAt: now,
    updatedAt: now,
  };

  await db.collection<ShelfItem>("shelves").insertOne(shelf);
  return NextResponse.json(shelf, { status: 201 });
}
