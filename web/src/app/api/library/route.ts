import { NextResponse } from "next/server";
import { getDb } from "@/lib/mongodb";
import { getSessionUser } from "@/lib/session";
import { readArchive } from "@/lib/archive";

export async function GET() {
  const user = await getSessionUser();
  if (!user) return NextResponse.json({ error: "Unauthorized" }, { status: 401 });

  return NextResponse.json(await readArchive(user.userId), {
    headers: { "Cache-Control": "private, no-store" },
  });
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
