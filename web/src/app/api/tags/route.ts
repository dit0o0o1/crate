import { NextResponse } from "next/server";
import { getDb } from "@/lib/mongodb";
import { getSessionUser } from "@/lib/session";

export async function PATCH(request: Request) {
  const user = await getSessionUser();
  if (!user) return NextResponse.json({ error: "Unauthorized" }, { status: 401 });

  const { tag, replacement } = await request.json();
  if (typeof tag !== "string" || !tag.trim() ||
      (replacement !== null && (typeof replacement !== "string" || !replacement.trim()))) {
    return NextResponse.json({ error: "Invalid tag" }, { status: 400 });
  }

  const db = await getDb();
  const name = tag.trim().toLowerCase();
  const next = replacement === null ? [] : [replacement.trim().toLowerCase()];
  const updatedAt = new Date().toISOString();
  await Promise.all(["albums", "artists", "songs"].map((collection) =>
    db.collection(collection).updateMany(
      { userId: user.userId, tags: name },
      [{ $set: {
        tags: { $setUnion: [
          { $filter: { input: "$tags", cond: { $ne: ["$$this", { $literal: name }] } } },
          { $literal: next },
        ] },
        updatedAt,
      } }]
    )
  ));
  return NextResponse.json({ ok: true });
}
