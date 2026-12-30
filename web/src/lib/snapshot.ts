import type { LibraryPayload } from "./types";

const store = "crate-private-v1";
const path = "/__crate_snapshot";
export function snapshotId() {
  return document.cookie.match(/(?:^|; *)crate_snapshot=([a-f0-9]{64})(?:;|$)/)?.[1];
}

async function key(id: string) {
  const bytes = Uint8Array.from(id.match(/../g)!, pair => parseInt(pair, 16));
  return crypto.subtle.importKey("raw", bytes, "AES-GCM", false, ["encrypt", "decrypt"]);
}

export async function forgetArchive() {
  try { await caches.delete(store); } catch { /* Browser storage may be disabled. */ }
}

export async function rememberArchive(id: string, archive: LibraryPayload) {
  try {
    const iv = crypto.getRandomValues(new Uint8Array(12));
    const bytes = new TextEncoder().encode(JSON.stringify({ archive, saved: Date.now() }));
    const encrypted = await crypto.subtle.encrypt({ name: "AES-GCM", iv }, await key(id), bytes);
    const cache = await caches.open(store);
    if (snapshotId() === id) await cache.put(path, new Response(new Blob([iv, encrypted])));
  } catch { /* Saving to MongoDB works independently of local storage. */ }
}

export async function readSnapshot() {
  try {
    const id = snapshotId();
    if (!id) return;
    const entry = await (await caches.open(store)).match(path);
    if (!entry) return;
    const bytes = new Uint8Array(await entry.arrayBuffer());
    const plain = await crypto.subtle.decrypt({ name: "AES-GCM", iv: bytes.slice(0, 12) }, await key(id), bytes.slice(12));
    if (snapshotId() !== id) return;
    const data = JSON.parse(new TextDecoder().decode(plain)) as { archive: LibraryPayload; saved: number };
    return { ...data, id };
  } catch { return; }
}
