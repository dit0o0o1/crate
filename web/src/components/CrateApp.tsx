"use client";
import { ArchiveReader } from "./ArchiveReader";
import { forgetArchive, readSnapshot, rememberArchive, snapshotId } from "@/lib/snapshot";

import React, { useCallback, useEffect, useMemo, useRef, useState } from "react";
import {
  ArrowDown,
  ArrowUp,
  ArrowRight,
  BookOpen,
  Check,
  ChevronLeft,
  ChevronRight,
  ClipboardPaste,
  Copy,
  Disc3,
  Layers,
  Download,
  Heart,
  LayoutGrid,
  List,
  LogOut,
  Play,
  Plus,
  Radio,
  RefreshCw,
  Search,
  Share,
  Trash2,
  User,
  X,
} from "lucide-react";
import {
  blankDraft,
  draftFromSpotify,
  formatDuration,
  formatMonthYear,
} from "@/lib/format";
import { CLEAR_LIBRARY_PHRASE } from "@/lib/types";
import type {
  ArtistSaveResult,
  AddItemDraft,
  AlbumItem,
  ArtistItem,
  LibraryPayload,
  SessionUser,
  ShelfItem,
  SongItem,
  SpotifyCatalogItem,
} from "@/lib/types";
import {
  ArtistPortrait,
  CompactStars,
  CoverArtwork,
  SectionRuleHeader,
  TapeTag,
  VinylSleeve,
} from "./EditorialUI";
import { AddToCrateModal } from "./AddToCrateModal";
import { AlbumDetailView } from "./AlbumDetailView";
import { ArtistCardModal, ShelfEditorModal, SongCardModal } from "./CardsModals";

type TabId = "spotify" | "library" | "deck" | "shelves" | "search" | "profile";
type ThemeMode = "light" | "dark" | "system";
type SortOption = "dateAdded" | "dateDiscovered" | "rating" | "artist" | "releaseYear" | "title";
type SubView =
  | { type: "root" }
  | { type: "allAlbums" }
  | { type: "allArtists" }
  | { type: "album"; albumId: string }
  | { type: "shelf"; shelfId: string };

interface MeResponse {
  autoSaveArtists?: boolean;
  authenticated: boolean;
  user: SessionUser | null;
  configured: { mongo: boolean; spotify: boolean };
  redirectUri: string;
}

function searchKey(value: string) {
  return value.toLowerCase().normalize("NFD").replace(/\p{M}/gu, "")
    .replace(/[’']/g, "").replace(/[^\p{L}\p{N}]+/gu, " ").trim() || value.trim().toLowerCase();
}

function rankCatalog(items: SpotifyCatalogItem[], query: string) {
  const key = searchKey(query);
  const words = key.split(" ");
  const artist = items.find(item => item.kind === "artist" && searchKey(item.title) === key);
  // Spotify ranks each type separately. Use its position within that type to break ties.
  const positions = new Map<string, number>();
  return items.map(item => {
    const position = positions.get(item.kind) ?? 0;
    positions.set(item.kind, position + 1);
    const title = searchKey(item.title);
    const by = searchKey(item.artistName);
    const combined = title + " " + by;
    let score = 0;
    if (item === artist) score = 7;
    else if (artist && item.kind !== "artist" && item.artistID === artist.id) score = 6;
    else if (title === key) score = 5;
    else if (by === key) score = 4;
    else if (title.startsWith(key)) score = 3;
    else if (by.startsWith(key) || combined.includes(key)) score = 2;
    else if (words.every(word => combined.includes(word))) score = 1;
    return { item, score, position };
  }).sort((a, b) => b.score - a.score || a.position - b.position).map(result => result.item);
}

function matchesTags(tags: string[], selected: string[]) {
  return !selected.length || selected.some(tag => tags.includes(tag));
}

function TagRow({ tags, selected, onChange, home = false, onBrowse }: {
  tags: string[];
  selected: string[];
  onChange: (tags: string[]) => void;
  home?: boolean;
  onBrowse?: () => void;
}) {
  if (!tags.length) return null;
  return (
    <section style={{ display: "flex", flexDirection: "column", gap: 10, minWidth: 0 }}>
      <div className={home ? "screen-pad" : undefined} style={{ display: "flex", gap: 14, alignItems: "center" }}>
        <h2 className={home ? "serif-title2" : "serif-headline"} style={{ flex: 1 }}>Tags</h2>
        {selected.length > 0 && (
          <button type="button" className="btn-plain" style={{ fontSize: "0.85rem" }}
            onClick={() => onChange([])}>Clear ({selected.length})</button>
        )}
        {onBrowse && (
          <button type="button" className="btn-plain" onClick={onBrowse}
            style={{ display: "inline-flex", alignItems: "center", gap: 4, fontSize: "0.85rem", color: selected.length ? "var(--accent)" : "var(--ink-secondary)" }}>
            {selected.length ? "Show results" : "See all"} <ArrowRight size={13} />
          </button>
        )}
      </div>
      <div className="shelf-scroll" role="group" aria-label="Filter by tags"
        style={{ gap: 8, paddingInline: home ? 20 : 0 }}>
        {tags.map(tag => {
          const active = selected.includes(tag);
          return (
            <button key={tag} type="button" aria-pressed={active}
              className={active ? "tape-tag clickable selected" : "tape-tag clickable"}
              style={{ flexShrink: 0, whiteSpace: "nowrap", minHeight: 36 }}
              onClick={() => onChange(active ? selected.filter(t => t !== tag) : [...selected, tag])}>
              {tag}{active && <X size={13} aria-hidden />}
            </button>
          );
        })}
      </div>
      {selected.length > 1 && <small className={home ? "screen-pad" : undefined}>Matches any selected tag</small>}
    </section>
  );
}

function ClearLibrary({ archive, user, onCleared }: {
  archive: LibraryPayload;
  user: SessionUser;
  onCleared: () => void;
}) {
  const dialog = useRef<HTMLDialogElement>(null);
  const [phrase, setPhrase] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const count = archive.albums.length + archive.artists.length + archive.songs.length + archive.shelves.length;
  const ready = phrase === CLEAR_LIBRARY_PHRASE && !busy && count > 0;

  async function clear() {
    if (!ready) return;
    setBusy(true);
    setError("");
    try {
      const result = await fetch("/api/library", {
        method: "DELETE",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ confirmation: phrase, userId: user.userId }),
      });
      if (!result.ok) throw new Error();
      dialog.current?.close();
      onCleared();
    } catch {
      setPhrase("");
      setError("Couldn’t confirm deletion. Refresh Crate to check your library.");
    } finally {
      setBusy(false);
    }
  }

  return (
    <>
      <button type="button" className="btn-plain" aria-haspopup="dialog"
        disabled={!count || busy}
        onClick={() => {
          setPhrase("");
          setError("");
          dialog.current?.showModal();
        }}
        style={{ width: "100%", display: "flex", alignItems: "center", gap: 10, padding: 14,
          color: "var(--ink-secondary)", fontSize: "0.9rem", opacity: count ? 1 : 0.5 }}>
        <Trash2 size={16} /> Delete entire library…
      </button>
      <dialog ref={dialog} className="clear-library" aria-labelledby="clear-heading"
        aria-describedby="clear-warning" onCancel={e => { if (busy) e.preventDefault(); }}
        onClose={() => setPhrase("")}>
        <button type="button" className="btn-plain" disabled={busy}
          style={{ color: "var(--accent)", minHeight: 44 }} onClick={() => dialog.current?.close()}>
          Cancel
        </button>
        <h2 className="serif-title2" id="clear-heading">Delete both libraries?</h2>
        <p id="clear-warning">This permanently deletes everything in Core and On Deck for <strong>{user.displayName || user.userId}</strong>, including notes, ratings, tags and shelves. You can’t undo this.</p>
        <div className="paper-card" style={{ padding: 12, lineHeight: 1.7 }}>
          Albums · {archive.albums.length} · Artists · {archive.artists.length}<br />
          Songs · {archive.songs.length} · Shelves · {archive.shelves.length}
        </div>
        <a href="/api/library/export" download="Crate-Library.json"
          style={{ display: "inline-flex", alignItems: "center", gap: 8, color: "var(--accent)", paddingBlock: 18 }}>
          <Download size={16} /> Export a copy first
        </a>
        <p style={{ margin: 0 }}>
          <label htmlFor="clear-confirm">Type <strong>{CLEAR_LIBRARY_PHRASE}</strong> to confirm</label>
        </p>
        <input className="crate-input" id="clear-confirm" value={phrase} disabled={busy}
          autoComplete="off" autoCorrect="off" autoCapitalize="characters" spellCheck={false}
          style={{ marginBlock: 12, fontSize: 16 }} onChange={e => setPhrase(e.target.value)} />
        {error && <p role="alert">{error}</p>}
        <button type="button" className="btn-primary" disabled={!ready} onClick={clear}
          style={{ width: "100%", minHeight: 46, background: ready ? "#ad2525" : "var(--rule)",
            color: ready ? "#fff" : "var(--ink-secondary)" }}>
          {busy ? "Deleting…" : "Delete both libraries forever"}
        </button>
      </dialog>
    </>
  );
}

export function CrateApp() {
  const [artistTip, setArtistTip] = useState(false);
  const [savingPreference, setSavingPreference] = useState(false);
  const [theme, setTheme] = useState<ThemeMode>(() => {
    const saved = typeof window !== "undefined" && window.localStorage.getItem("crate.theme");
    return saved === "dark" || saved === "system" ? saved : "light";
  });
  const [spotifyCache] = useState<SpotifyCache>(() => new Map());
  const [me, setMe] = useState<MeResponse | null>(null);
  const [snapshot, setSnapshot] = useState<Awaited<ReturnType<typeof readSnapshot>>>();
  const [activeKey, setActiveKey] = useState<string>();
  const [openingFailed, setOpeningFailed] = useState(false);
  const [openingAttempt, retryOpening] = useState(0);
  const [loadingAuth, setLoadingAuth] = useState(true);
  const [authErrorBanner] = useState(() =>
    typeof window === "undefined" ? null : new URLSearchParams(window.location.search).get("authError")
  );

  const [liveLibrary, setLibrary] = useState<LibraryPayload>({
    albums: [],
    artists: [],
    songs: [],
    shelves: [],
  });
  const archive = loadingAuth && snapshot ? snapshot.archive : liveLibrary;
  const [loadingLibrary, setLoadingLibrary] = useState(false);

  const [tab, setTab] = useState<TabId>("library");
  const [moving, setMoving] = useState<string | null>(null);
  const library = useMemo(() => {
    if (tab !== "library" && tab !== "deck") return archive;
    const belongs = (item: { onDeck?: boolean }) => Boolean(item.onDeck) === (tab === "deck");
    return {
      albums: archive.albums.filter(belongs),
      artists: archive.artists.filter(belongs),
      songs: archive.songs.filter(belongs),
      shelves: archive.shelves,
    };
  }, [archive, tab]);
  const [subView, setSubView] = useState<SubView>({ type: "root" });
  const albumOrigin = useRef<{ view: SubView; top: number }>({ view: { type: "root" }, top: 0 });
  function openSavedAlbum(albumId: string) {
    if (subView.type !== "album") {
      rememberScreen("saved");
      albumOrigin.current = { view: subView, top: window.scrollY };
    }
    setSubView({ type: "album", albumId });
    window.scrollTo(0, 0);
  }
  function backFromAlbum() {
    const { view, top } = albumOrigin.current;
    setSubView(view);
    requestAnimationFrame(() => window.scrollTo(0, top));
  }

  // Spotify live state
  const [nowPlaying, setNowPlaying] = useState<SpotifyCatalogItem | null>(null);
  const [nowPlayingActive, setNowPlayingActive] = useState(true);
  const [refreshingNow, setRefreshingNow] = useState(false);
  const [linkInput, setLinkInput] = useState("");
  const [showLinkBox, setShowLinkBox] = useState(false);
  const [importingLink, setImportingLink] = useState(false);

  // Modals
  const [addDraft, setAddDraft] = useState<AddItemDraft | null>(null);
  const [artistModalName, setArtistModalName] = useState<string | null>(null);
  const [songModalId, setSongModalId] = useState<string | null>(null);
  const [shelfEditorTarget, setShelfEditorTarget] = useState<{ open: boolean; shelf: ShelfItem | null }>({
    open: false,
    shelf: null,
  });
  const [shelfPickerShelfId, setShelfPickerShelfId] = useState<string | null>(null);

  // All Albums state
  const [sortOption, setSortOption] = useState<SortOption>("dateAdded");
  const [albumsReversed, setAlbumsReversed] = useState(false);
  const [albumSelection, setAlbumSelection] = useState<string[]>([]);
  const [displayMode, setDisplayMode] = useState<"grid" | "list">("grid");

  // Search state
  const [searchScope, setSearchScope] = useState<"crate" | "spotify">("crate");
  const [searchQuery, setSearchQuery] = useState("");
  const [tagSelection, setTagSelection] = useState<string[]>([]);
  const [searchDetail, setSearchDetail] = useState<SpotifyCatalogItem | null>(null);
  const searchPosition = useRef(0);
  const [spotifyResults, setSpotifyResults] = useState<SpotifyCatalogItem[]>([]);
  const [resultsQuery, setResultsQuery] = useState("");
  const searchingSpotify = !!searchQuery.trim() && searchQuery.trim() !== resultsQuery;
  const [hydratingId, setHydratingId] = useState<string | null>(null);

  // Toast
  const [toast, setToast] = useState<string | null>(null);
  const toastTimer = useRef<ReturnType<typeof setTimeout> | null>(null);

  const showToast = useCallback((message: string) => {
    setToast(message);
    if (toastTimer.current) clearTimeout(toastTimer.current);
    toastTimer.current = setTimeout(() => setToast(null), 3200);
  }, []);

  // Prepare the offline app shell
  useEffect(() => {
    if ("serviceWorker" in navigator) {
      navigator.serviceWorker.register("/sw.js").then(() => navigator.serviceWorker.ready)
        .then(reg => reg.active?.postMessage("prepare-shell")).catch(() => {});
    }
    if (authErrorBanner) window.history.replaceState({}, "", "/");
  }, [authErrorBanner]);

  useEffect(() => {
    document.documentElement.setAttribute("data-theme", theme);
    window.localStorage.setItem("crate.theme", theme);
  }, [theme]);

  const loadLibrary = useCallback(async () => {
    setLoadingLibrary(true);
    try {
      const res = await fetch("/api/library", { cache: "no-store" });
      if (res.ok) {
        const data = (await res.json()) as LibraryPayload;
        setLibrary(data);
      }
    } finally {
      setLoadingLibrary(false);
    }
  }, []);

  const refreshNowPlaying = useCallback(async () => {
    setRefreshingNow(true);
    try {
      const res = await fetch("/api/spotify/now-playing", { cache: "no-store" });
      if (res.ok) {
        const data = (await res.json()) as {
          item: SpotifyCatalogItem | null;
          isCurrentlyPlaying: boolean;
        };
        setNowPlaying(data.item);
        setNowPlayingActive(data.isCurrentlyPlaying);
      }
    } catch {
      // Keep the previous playback state on a temporary network failure.
    } finally {
      setRefreshingNow(false);
    }
  }, []);

  // Verify the session and fetch its archive in one request.
  useEffect(() => {
    const controller = new AbortController();
    let finished = false;
    void readSnapshot().then(data => {
      if (!finished && !controller.signal.aborted) setSnapshot(data);
    });
    const deadline = window.setTimeout(() => {
      controller.abort();
      setOpeningFailed(true);
    }, 15000);
    async function openArchive() {
      try {
        const res = await fetch("/api/me?archive=1", {
          cache: "no-store", signal: controller.signal,
        });
        if (!res.ok) throw new Error("Archive unavailable");
        const { archive, cacheKey, ...session } = await res.json() as MeResponse & { archive?: LibraryPayload; cacheKey?: string };
        if (controller.signal.aborted) return;
        if (session.authenticated && !archive) throw new Error("Missing archive");
        if (session.authenticated) setRefreshingNow(true);
        finished = true;
        setSnapshot(undefined);
        if (archive) {
          if (snapshotId() && cacheKey !== snapshotId()) { window.location.reload(); return; }
          setActiveKey(cacheKey && cacheKey === snapshotId() ? cacheKey : undefined);
          setLibrary(archive);
        } else {
          setActiveKey(undefined);
          void forgetArchive();
        }
        setMe(session);
        setLoadingAuth(false);
      } catch {
        if (!controller.signal.aborted) setOpeningFailed(true);
      } finally {
        window.clearTimeout(deadline);
      }
    }
    void openArchive();
    return () => { window.clearTimeout(deadline); controller.abort(); };
  }, [openingAttempt]);

  useEffect(() => {
    if (!activeKey || loadingAuth) return;
    const timer = window.setTimeout(() => void rememberArchive(activeKey, archive), 150);
    return () => window.clearTimeout(timer);
  }, [activeKey, archive, loadingAuth]);

  useEffect(() => {
    const key = activeKey ?? snapshot?.id;
    function checkAccount() {
      if (key && snapshotId() !== key) window.location.reload();
    }
    function reconnect() {
      if (!loadingAuth) return;
      setOpeningFailed(false);
      retryOpening(n => n+1);
    }
    function offline() {
      if (!activeKey || loadingAuth) return;
      setSnapshot({id:activeKey, archive:archive, saved:Date.now()});
      setOpeningFailed(true);
      setLoadingAuth(true);
    }
    window.addEventListener("online", reconnect);
    window.addEventListener("offline", offline);
    window.addEventListener("pageshow", checkAccount);
    document.addEventListener("visibilitychange", checkAccount);
    const poll = key ? window.setInterval(checkAccount, 10000) : undefined;
    return () => {
      window.clearInterval(poll);
      window.removeEventListener("online", reconnect);
      window.removeEventListener("offline", offline);
      window.removeEventListener("pageshow", checkAccount);
      document.removeEventListener("visibilitychange", checkAccount);
    };
  }, [loadingAuth, activeKey, snapshot, archive]);

  // Auto-refresh Spotify Now Playing whenever user switches back to Crate
  useEffect(() => {
    if (!me?.authenticated) return;
    void refreshNowPlaying();
    const onVisible = () => {
      if (document.visibilityState === "visible") {
        refreshNowPlaying();
      }
    };
    document.addEventListener("visibilitychange", onVisible);
    return () => document.removeEventListener("visibilitychange", onVisible);
  }, [me?.authenticated, refreshNowPlaying]);

  // Debounced live Spotify search
  useEffect(() => {
    if (!me?.authenticated || searchScope !== "spotify") return;
    const trimmed = searchQuery.trim();
    if (!trimmed) return;
    const controller = new AbortController();
    const timer = setTimeout(async () => {
      try {
        const res = await fetch(`/api/spotify/search?q=${encodeURIComponent(trimmed)}`, {
          signal: controller.signal,
        });
        if (!res.ok) throw new Error();
        const data = (await res.json()) as { items: SpotifyCatalogItem[] };
        if (!controller.signal.aborted) setSpotifyResults(rankCatalog(data.items || [], trimmed));
      } catch {
        if (!controller.signal.aborted) setSpotifyResults([]);
      } finally {
        if (!controller.signal.aborted) setResultsQuery(trimmed);
      }
    }, 300);
    return () => {
      clearTimeout(timer);
      controller.abort();
    };
  }, [me?.authenticated, searchScope, searchQuery]);

  // Derived data
  const allTags = useMemo(() => {
    const counts = new Map<string, number>();
    for (const t of [
      ...library.albums.flatMap((a) => a.tags),
      ...library.artists.flatMap((a) => a.tags),
      ...library.songs.flatMap((s) => s.tags),
    ]) {
      counts.set(t, (counts.get(t) ?? 0) + 1);
    }
    return [...counts.entries()]
      .sort((a, b) => (b[1] !== a[1] ? b[1] - a[1] : a[0].localeCompare(b[0])))
      .map(([tag]) => tag);
  }, [library]);
  const searchTags = tagSelection.filter(tag => allTags.includes(tag));
  const [artistFilter, setArtistFilter] = useState("");
  const artistEntries = useMemo(() => {
    const entries = new Map<string, ArtistItem>();
    for (const artist of library.artists) {
      const key = artist.name.trim().toLowerCase();
      if (!key) continue;
      const previous = entries.get(key);
      if (!previous || artist.addedAt > previous.addedAt) entries.set(key, artist);
    }
    return entries;
  }, [library.artists]);
  const artistNames = useMemo(() => [...artistEntries.values()]
    .map(artist => artist.name.trim()).sort((a, b) => a.localeCompare(b)), [artistEntries]);
  const recentArtists = useMemo(() => [...artistEntries.values()]
    .sort((a, b) => b.addedAt.localeCompare(a.addedAt))
    .slice(0, 12).map(artist => artist.name.trim()), [artistEntries]);

  const favoriteTrackCount = useMemo(() => {
    const albumFavs = library.albums.reduce(
      (sum, a) => sum + a.tracks.filter((t) => t.isFavorite).length,
      0
    );
    const songFavs = library.songs.filter((s) => s.isFavorite).length;
    return albumFavs + songFavs;
  }, [library]);

  // MARK: - Actions (MongoDB + Spotify)

  const openSpotifyItemForAdd = async (item: SpotifyCatalogItem, sourceLabel: string) => {
    setHydratingId(item.id);
    try {
      if ((item.kind === "album" || item.kind === "song") && item.tracks.length === 0) {
        const res = await fetch(
          `/api/spotify/hydrate?kind=${encodeURIComponent(item.kind)}&id=${encodeURIComponent(item.id)}`
        );
        if (res.ok) {
          const full = (await res.json()) as SpotifyCatalogItem;
          setAddDraft(draftFromSpotify(full, sourceLabel));
          return;
        }
      }
      setAddDraft(draftFromSpotify(item, sourceLabel));
    } finally {
      setHydratingId(null);
    }
  };

  const importSpotifyLink = async (raw: string) => {
    const trimmed = raw.trim();
    if (!trimmed) return;
    setImportingLink(true);
    try {
      const res = await fetch("/api/spotify/import-link", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ raw: trimmed }),
      });
      const data = await res.json();
      if (!res.ok) {
        showToast(data.error || "Could not import Spotify link");
        return;
      }
      setLinkInput("");
      setShowLinkBox(false);
      setAddDraft(draftFromSpotify(data as SpotifyCatalogItem, "Copied from Spotify"));
    } finally {
      setImportingLink(false);
    }
  };

  const handlePasteFromClipboard = async () => {
    try {
      const text = await navigator.clipboard.readText();
      if (text && /spotify/i.test(text)) {
        await importSpotifyLink(text);
        return;
      }
    } catch {
      // Safari / non-focused clipboard fallback: open manual paste input
    }
    setShowLinkBox(true);
  };

  const playOnSpotify = async (title: string, artist: string, spotifyURI?: string | null) => {
    if (!spotifyURI) {
      const q = encodeURIComponent(`${title} ${artist}`);
      window.open(`https://open.spotify.com/search/${q}`, "_blank");
      showToast(`Searching “${title}” in Spotify…`);
      return;
    }

    try {
    const res = await fetch("/api/spotify/play", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ spotifyURI }),
    });
    const data = (await res.json()) as { outcome: string; webUrl: string | null };
    if (data.outcome === "started") {
      showToast(`Playing “${title}” on Spotify`);
      setTimeout(() => refreshNowPlaying(), 1200);
    } else if (data.webUrl) {
      showToast(`Opening “${title}” in Spotify…`);
      window.location.href = data.webUrl;
    } else {
      showToast("Open Spotify on your phone to start playback");
    }
    } catch { showToast("Couldn’t reach Spotify. Try again."); }
  };

  const openInSpotify = (label: string, spotifyURI?: string | null) => {
    if (spotifyURI) {
      const m = spotifyURI.match(/spotify:(album|artist|track):([A-Za-z0-9]+)/);
      if (m) {
        window.open(`https://open.spotify.com/${m[1]}/${m[2]}`, "_blank");
        return;
      }
    }
    window.open(`https://open.spotify.com/search/${encodeURIComponent(label)}`, "_blank");
  };

  const createShelf = async (name: string, moodTag = "", summary = ""): Promise<ShelfItem | null> => {
    const res = await fetch("/api/shelves", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ name, moodTag, summary }),
    });
    if (!res.ok) return null;
    const shelf = (await res.json()) as ShelfItem;
    setLibrary((prev) => ({ ...prev, shelves: [...prev.shelves, shelf] }));
    return shelf;
  };

  const updateShelf = async (id: string, patch: Partial<ShelfItem>) => {
    const res = await fetch(`/api/shelves/${id}`, {
      method: "PATCH",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(patch),
    });
    if (!res.ok) return;
    const updated = (await res.json()) as ShelfItem;
    setLibrary((prev) => ({
      ...prev,
      shelves: prev.shelves.map((s) => (s.id === id ? updated : s)),
    }));
  };

  const deleteShelf = async (id: string) => {
    await fetch(`/api/shelves/${id}`, { method: "DELETE" });
    setLibrary((prev) => ({
      ...prev,
      shelves: prev.shelves.filter((s) => s.id !== id),
    }));
    setSubView({ type: "root" });
    showToast("Shelf deleted");
  };

  const toggleAlbumOnShelf = async (shelf: ShelfItem, albumId: string) => {
    const nextIds = shelf.albumIds.includes(albumId)
      ? shelf.albumIds.filter((id) => id !== albumId)
      : [...shelf.albumIds, albumId];
    await updateShelf(shelf.id, { albumIds: nextIds });
  };

  async function changeAutoSave(enabled: boolean) {
    if (savingPreference) return;
    setSavingPreference(true);
    try {
      const res = await fetch("/api/me", {
        method: "PATCH", headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ autoSaveArtists: enabled }),
      });
      if (!res.ok) throw new Error();
      setMe(prev => prev && { ...prev, autoSaveArtists: enabled });
    } catch {
      showToast("Couldn’t save your setting. Try again.");
    } finally {
      setSavingPreference(false);
    }
  }

  function musicSaved(created: AlbumItem | SongItem, result?: ArtistSaveResult) {
    const added = result?.addedArtists;
    if (added?.length) setLibrary(prev => ({ ...prev, artists: [...added, ...prev.artists] }));
    if (result?.showArtistTip) {
      setArtistTip(true);
      return;
    }
    const destination = created.onDeck ? "On Deck" : "Core";
    showToast(result?.artistSaveFailed ? "Music saved. Couldn’t complete the artist step."
      : `Saved “${created.title}” to ${destination}${added?.length ? " with " + added.length + (added.length === 1 ? " artist" : " artists") : ""}`);
  }

  const saveAlbum = async (payload: Parameters<React.ComponentProps<typeof AddToCrateModal>["onSaveAlbum"]>[0]) => {
    const res = await fetch("/api/albums", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(payload),
    });
    if (!res.ok) throw new Error("Album save failed");
    const { artistResult, ...created } = (await res.json()) as AlbumItem & { artistResult?: ArtistSaveResult };
    setLibrary((prev) => ({
      ...prev,
      albums: [created, ...prev.albums],
      shelves: prev.shelves.map((s) =>
        payload.shelfIds.includes(s.id) && !s.albumIds.includes(created.id)
          ? { ...s, albumIds: [...s.albumIds, created.id] }
          : s
      ),
    }));
    musicSaved(created, artistResult);
  };

  // Serialize full track-list writes so rapid taps persist in the order made.
  const albumWrites = useRef(new Map<string, Promise<void>>());
  const updateAlbum = async (id: string, patch: Partial<AlbumItem>) => {
    // Optimistic update
    setLibrary((prev) => ({
      ...prev,
      albums: prev.albums.map((a) => (a.id === id ? { ...a, ...patch } : a)),
    }));
    const previous = albumWrites.current.get(id) ?? Promise.resolve();
    const write = previous.then(async () => {
      const res = await fetch(`/api/albums/${id}`, {
        method: "PATCH",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(patch),
      });
      if (!res.ok) throw new Error();
      const updated = (await res.json()) as AlbumItem;
      if (albumWrites.current.get(id) === write) {
        setLibrary((prev) => ({
          ...prev,
          albums: prev.albums.map((a) => (a.id === id ? updated : a)),
        }));
      }
    }).catch(() => {
      showToast("Couldn’t save album changes. Please try again.");
    });
    albumWrites.current.set(id, write);
    await write;
    if (albumWrites.current.get(id) === write) albumWrites.current.delete(id);
  };

  const deleteAlbum = async (id: string) => {
    await fetch(`/api/albums/${id}`, { method: "DELETE" });
    setLibrary((prev) => ({
      ...prev,
      albums: prev.albums.filter((a) => a.id !== id),
      shelves: prev.shelves.map((s) => ({
        ...s,
        albumIds: s.albumIds.filter((aid) => aid !== id),
      })),
    }));
    setSubView({ type: "root" });
    showToast("Removed album from Crate");
  };

  const saveArtist = async (payload: Parameters<React.ComponentProps<typeof AddToCrateModal>["onSaveArtist"]>[0]) => {
    const res = await fetch("/api/artists", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(payload),
    });
    if (!res.ok) throw new Error("Save failed");
    const created = (await res.json()) as ArtistItem;
    setLibrary((prev) => ({ ...prev, artists: [created, ...prev.artists] }));
    showToast(`Saved “${created.name}” to ${created.onDeck ? "On Deck" : "Core"}`);
  };

  const updateArtist = async (id: string, patch: Partial<ArtistItem>) => {
    setLibrary((prev) => ({
      ...prev,
      artists: prev.artists.map((a) => (a.id === id ? { ...a, ...patch } : a)),
    }));
    const res = await fetch(`/api/artists/${id}`, {
      method: "PATCH",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(patch),
    });
    if (res.ok) {
      const updated = (await res.json()) as ArtistItem;
      setLibrary((prev) => ({
        ...prev,
        artists: prev.artists.map((a) => (a.id === id ? updated : a)),
      }));
    }
  };

  const saveSong = async (payload: Parameters<React.ComponentProps<typeof AddToCrateModal>["onSaveSong"]>[0]) => {
    const res = await fetch("/api/songs", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(payload),
    });
    if (!res.ok) throw new Error("Save failed");
    const { artistResult, ...created } = (await res.json()) as SongItem & { artistResult?: ArtistSaveResult };
    setLibrary((prev) => ({ ...prev, songs: [created, ...prev.songs] }));
    musicSaved(created, artistResult);
  };

  const updateSong = async (id: string, patch: Partial<SongItem>) => {
    setLibrary((prev) => ({
      ...prev,
      songs: prev.songs.map((s) => (s.id === id ? { ...s, ...patch } : s)),
    }));
    const res = await fetch(`/api/songs/${id}`, {
      method: "PATCH",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(patch),
    });
    if (res.ok) {
      const updated = (await res.json()) as SongItem;
      setLibrary((prev) => ({
        ...prev,
        songs: prev.songs.map((s) => (s.id === id ? updated : s)),
      }));
    }
  };

  const deleteSong = async (id: string) => {
    await fetch(`/api/songs/${id}`, { method: "DELETE" });
    setLibrary((prev) => ({ ...prev, songs: prev.songs.filter((s) => s.id !== id) }));
    showToast("Removed song from Crate");
  };

  // MARK: - Loading / Auth Gate

  if (loadingAuth && snapshot && openingFailed) return <ArchiveReader {...snapshot} failed={openingFailed}
    retry={() => { setOpeningFailed(false); retryOpening(n => n+1); }} />;

  if (loadingAuth && openingFailed) {
    return (
      <div className="crate-shell">
        <div
          className="crate-container screen-pad"
          style={{ display: "flex", flexDirection: "column", alignItems: "center", justifyContent: "center", gap: "12px" }}
        >
          <div className="serif-title" style={{ letterSpacing: "0.14em" }}>CRATE</div>
          <>
            <span role="alert">Couldn’t open your archive.</span>
            <button className="btn-outline" onClick={() => {
              setOpeningFailed(false);
              retryOpening(n => n + 1);
            }}>Try again</button>
          </>
        </div>
      </div>
    );
  }

  if (!loadingAuth && !me?.authenticated) {
    return (
      <WelcomeSignInScreen
        me={me}
        authError={authErrorBanner}
        onCopyRedirect={(uri) => {
          navigator.clipboard?.writeText(uri);
          showToast("Copied Redirect URI");
        }}
        toast={toast}
      />
    );
  }

  // MARK: - Active Subview resolution

  function moveButton(kind: "albums" | "artists" | "songs", item: AlbumItem | ArtistItem | SongItem) {
    const onDeck = !item.onDeck;
    const destination = onDeck ? "On Deck" : "Core";
    return (
      <button type="button" className="btn-outline" disabled={!!moving}
        onClick={async () => {
          setMoving(item.id);
          try {
            if (kind === "albums") await albumWrites.current.get(item.id);
            const res = await fetch(`/api/${kind}/${item.id}`, {
              method: "PATCH",
              headers: { "Content-Type": "application/json" },
              body: JSON.stringify({ onDeck }),
            });
            if (!res.ok) throw new Error();
            setLibrary(prev => ({
              ...prev,
              [kind]: prev[kind].map(row => row.id === item.id ? { ...row, onDeck } : row),
            }));
            if (kind === "albums") backFromAlbum();
            if (kind === "artists") setArtistModalName(null);
            if (kind === "songs") setSongModalId(null);
            showToast(`Moved to ${destination}`);
          } catch {
            showToast("Couldn’t move this item. Please try again.");
          } finally {
            setMoving(null);
          }
        }}>
        <ArrowRight size={15} /> {moving === item.id ? "Moving…" : "Move to " + destination}
      </button>
    );
  }

  const activeAlbum =
    subView.type === "album"
      ? archive.albums.find((a) => a.id === subView.albumId) ?? null
      : null;

  const activeShelf =
    subView.type === "shelf"
      ? library.shelves.find((s) => s.id === subView.shelfId) ?? null
      : null;

  const activeSongModal = songModalId
    ? archive.songs.find((s) => s.id === songModalId) ?? null
    : null;

  const activeArtistEntry = artistModalName
    ? artistEntries.get(artistModalName.trim().toLowerCase())
    : undefined;

  const todayString = new Date().toLocaleDateString("en-US", {
    weekday: "long",
    month: "long",
    day: "numeric",
  });

  // MARK: - Render subviews & tabs

  const browseTag = (tag: string) => {
    setArtistModalName(null);
    setSongModalId(null);
    setSubView({ type: "root" });
    setTab("search");
    setSearchScope("crate");
    setSearchQuery("");
    setTagSelection([tag]);
    window.scrollTo(0, 0);
  };

  const changeTag = async (tag: string, replacement: string | null) => {
    try {
      const response = await fetch("/api/tags", {
        method: "PATCH",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ tag, replacement }),
      });
      if (!response.ok) throw new Error();
      await loadLibrary();
      const updateSelection = (current: string[]) => Array.from(new Set(
        current.flatMap(t => t !== tag ? [t] : replacement ? [replacement] : [])
      ));
      setTagSelection(updateSelection);
      setAlbumSelection(updateSelection);
    } catch {
      showToast("Couldn’t update tags. Please try again.");
    }
  };

  const linkButton = <button type="button" className="btn-outline" disabled={importingLink}
    style={{padding:"8px 11px",fontSize:13,minHeight:40,flexShrink:0}}
    onClick={handlePasteFromClipboard}>
    <ClipboardPaste size={14}/>{importingLink ? "Importing…" : "Paste Link"}
  </button>;
  const linkBox = <>
          {showLinkBox && (
            <div className="paper-card" style={{ padding: 10, display: "flex", gap: 8, marginBottom: 12 }}>
              <input
                className="crate-input"
                style={{ minWidth: 0 }} aria-label="Spotify link" placeholder="Paste Spotify link"
                value={linkInput}
                onChange={(e) => setLinkInput(e.target.value)}
                onKeyDown={(e) => e.key === "Enter" && importSpotifyLink(linkInput)}
                autoFocus
              />
              <button
                type="button"
                className="btn-primary"
                disabled={importingLink || !linkInput.trim()}
                onClick={() => importSpotifyLink(linkInput)}
              >
                {importingLink ? "…" : "Import"}
              </button>
              <button
                type="button"
                className="btn-plain"
                aria-label="Close paste box"
                onClick={() => setShowLinkBox(false)}
              >
                <X size={16} color="var(--ink-tertiary)" />
              </button>
            </div>
          )}
  </>;
  const renderArtist = (name: string) => {
    const saved = artistEntries.get(name.toLowerCase());
    return (
      <button
        key={name}
        type="button"
        className="btn-plain"
        onClick={() => setArtistModalName(name)}
        style={{ display: "flex", alignItems: "center", gap: "12px", padding: "4px 0", textAlign: "left" }}
      >
        <ArtistPortrait name={name} imageURL={saved?.imageURL} seed={saved?.artworkSeed || name} size={44} />
        <div style={{ flex: 1 }}>
          <div className="serif-tile">{name}</div>
          <div style={{ fontSize: "0.78rem", color: "var(--ink-secondary)" }}>Artist</div>
        </div>
        <ChevronRight size={15} color="var(--ink-tertiary)" />
      </button>
    );
  };

  const renderLibraryTab = () => {
    const isEmpty =
      library.albums.length === 0 && library.artists.length === 0 && library.songs.length === 0;

    return (
      <div style={{ display: "flex", flexDirection: "column", gap: "24px" }}>
        {/* Editorial Header */}
        <div className="screen-pad" style={{ display: "flex", flexDirection: "column", gap: "6px" }}>
          <div style={{ display: "flex", alignItems: "center", gap: "10px" }}>
            <span suppressHydrationWarning style={{ fontSize: "0.82rem", color: "var(--ink-secondary)" }}>{todayString}</span>
            <span style={{ display: "inline-flex", alignItems: "center" }}>
              <span style={{ width: "32px", height: "1px", background: "var(--accent)", opacity: 0.45 }} />
              <span style={{ width: "4px", height: "4px", borderRadius: "999px", background: "var(--accent)", opacity: 0.65 }} />
            </span>
            <span style={{ flex: 1 }} />
            <span
              style={{
                fontFamily: "var(--font-serif), Georgia, serif",
                fontSize: "0.78rem",
                fontWeight: 600,
                letterSpacing: "0.18em",
              }}
            >
              CRATE
            </span>
          </div>

          <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between" }}>
            <h1 className="serif-display">{tab === "deck" ? "On Deck" : "Core"}</h1>
            <button
              type="button"
              className="btn-icon-circle"
              aria-label="Add manually"
              onClick={() => setAddDraft(blankDraft("album"))}
            >
              <Plus size={18} />
            </button>
          </div>
          {tab === "deck" && <p style={{ color: "var(--ink-secondary)", margin: 0, lineHeight: 1.45 }}>
            Music you’re still getting to know. Open an item to move it to Core.
          </p>}
        </div>

        {/* Now playing */}
        <div className="screen-pad" style={{ display: "flex", flexDirection: "column", gap: "10px" }}>
          {!nowPlaying && (loadingAuth || refreshingNow) ? (
            <div className="paper-card" style={{ minHeight: 70, display: "flex", alignItems: "center", gap: 12, padding: "10px 12px" }} aria-hidden="true">
              <div style={{ width: 48, height: 48, borderRadius: 5, background: "var(--paper-sunken)" }} />
              <div style={{ width: "45%", height: 10, borderRadius: 5, background: "var(--paper-sunken)" }} />
            </div>
          ) : nowPlaying ? (
            <div
              className="paper-card"
              style={{ display: "flex", alignItems: "center", gap: "12px", padding: "10px 12px" }}
            >
              <button
                type="button"
                className="btn-plain"
                onClick={() => playOnSpotify(nowPlaying.title, nowPlaying.artistName, nowPlaying.spotifyURI)}
                style={{ display: "flex", alignItems: "center", gap: "12px", flex: 1, minWidth: 0, textAlign: "left" }}
              >
                <CoverArtwork
                  title={nowPlaying.title}
                  artist={nowPlaying.artistName}
                  artworkURL={nowPlaying.artworkURL}
                  seed={nowPlaying.artworkSeed}
                  size={44}
                  radius={6}
                />
                <div style={{ minWidth: 0, flex: 1 }}>
                  <div
                    style={{
                      display: "flex",
                      alignItems: "center",
                      gap: "5px",
                      fontSize: "0.72rem",
                      fontWeight: 500,
                      color: "var(--accent)",
                    }}
                  >
                    <Radio size={11} />
                    <span>
                      {nowPlayingActive ? "Now playing on Spotify" : "Recently played on Spotify"}
                    </span>
                  </div>
                  <div
                    style={{
                      fontSize: "0.9rem",
                      fontWeight: 500,
                      whiteSpace: "nowrap",
                      overflow: "hidden",
                      textOverflow: "ellipsis",
                    }}
                  >
                    {nowPlaying.title} · {nowPlaying.artistName}
                  </div>
                </div>
              </button>

              <button
                type="button"
                className="btn-primary"
                style={{ padding: "7px 12px", fontSize: "0.78rem" }}
                disabled={hydratingId === nowPlaying.id}
                onClick={() =>
                  openSpotifyItemForAdd(
                    nowPlaying,
                    nowPlayingActive ? "Now playing on Spotify" : "Recently played on Spotify"
                  )
                }
              >
                <Plus size={13} /> {hydratingId === nowPlaying.id ? "…" : "Add"}
              </button>
            </div>
          ) : (
            <div
              className="paper-card"
              style={{ display: "flex", alignItems: "center", justifyContent: "space-between", padding: "11px 14px", gap: "10px" }}
            >
              <span style={{ display: "inline-flex", alignItems: "center", gap: "8px", fontSize: "0.82rem", color: "var(--ink-secondary)" }}>
                <Radio size={15} color="var(--ink-tertiary)" />
                Play something on Spotify to quick-add it here
              </span>
              <button
                type="button"
                className="btn-plain"
                onClick={refreshNowPlaying}
                style={{ color: "var(--accent)", fontSize: "0.8rem", fontWeight: 600, display: "inline-flex", alignItems: "center", gap: "4px" }}
              >
                <RefreshCw size={12} /> {refreshingNow ? "…" : "Refresh"}
              </button>
            </div>
          )}

        </div>

        {/* Welcome Empty State or Curated Shelves */}
        {loadingAuth && !snapshot ? (
          <div className="shelf-scroll" role="status" aria-label="Loading library">
            {[0, 1, 2].map(n => <div key={n} style={{flex:"0 0 132px", height:132, borderRadius:5, background:"var(--paper-sunken)"}} />)}
          </div>
        ) : loadingLibrary ? (
          <div className="screen-pad" style={{ color: "var(--ink-secondary)", fontSize: "0.9rem" }}>
            Loading your Crate…
          </div>
        ) : isEmpty ? (
          <div className="screen-pad">
            <div className="paper-card" style={{ padding: "20px", display: "flex", flexDirection: "column", gap: "14px" }}>
              <SectionRuleHeader title={tab === "deck" ? "On Deck" : "Start Your Collection"} />
              <h2 className="serif-title2">{tab === "deck" ? "What caught your ear?" : "Only the records you truly love."}</h2>
              <p style={{ margin: 0, fontSize: "0.9rem", color: "var(--ink-secondary)", lineHeight: 1.5 }}>
                {tab === "deck" ? "Find an album, artist, or song and choose Add to On Deck." : "Choose Add to Core for music you want to keep."}
              </p>
              <div style={{ display: "flex", gap: "10px", flexWrap: "wrap" }}>
                <button
                  type="button"
                  className="btn-primary"
                  onClick={() => {
                    setSearchScope("spotify");
                    setTab("search");
                  }}
                >
                  <Search size={14} /> Search Spotify
                </button>
                <button
                  type="button"
                  className="btn-outline"
                  onClick={() => setAddDraft(blankDraft("album"))}
                >
                  Add manually
                </button>
              </div>
            </div>
          </div>
        ) : (
          <>

            {library.albums.length > 0 && (
              <div style={{ display: "flex", flexDirection: "column", gap: "12px" }}>
                <div className="screen-pad" style={{ display: "flex", justifyContent: "space-between", alignItems: "baseline" }}>
                  <h2 className="serif-title2">Albums</h2>
                  <button
                    type="button"
                    className="btn-plain"
                  aria-label="See all albums"
                    onClick={() => { rememberScreen("root"); setSubView({ type: "allAlbums" }); window.scrollTo(0, 0); }}
                    style={{ display: "inline-flex", alignItems: "center", gap: "4px", fontSize: "0.85rem", color: "var(--ink-secondary)" }}
                  >
                    See all <ArrowRight size={13} />
                  </button>
                </div>
                <div className="shelf-scroll">
                  {library.albums.slice(0, 12).map((album) => (
                    <AlbumTile
                      key={album.id}
                      album={album}
                      onClick={() => openSavedAlbum(album.id)}
                    />
                  ))}
                </div>
              </div>
            )}
            {recentArtists.length > 0 && (
              <section style={{ display: "flex", flexDirection: "column", gap: 12 }}>
                <div className="screen-pad" style={{ display: "flex", justifyContent: "space-between", alignItems: "baseline" }}>
                  <h2 className="serif-title2">Artists</h2>
                  <button type="button" className="btn-plain" aria-label="See all artists"
                    style={{ display: "inline-flex", alignItems: "center", gap: 4, fontSize: "0.85rem", color: "var(--ink-secondary)" }}
                    onClick={() => {
                      rememberScreen("root");
                      setArtistFilter("");
                      setSubView({ type: "allArtists" });
                      window.scrollTo(0, 0);
                    }}>
                    See all <ArrowRight size={13} />
                  </button>
                </div>
                <div className="shelf-scroll">
                  {recentArtists.map(name => {
                    const entry = artistEntries.get(name.toLowerCase());
                    return <button key={name} type="button" className="btn-plain"
                      style={{ width: 132, flexShrink: 0, display: "flex", flexDirection: "column", gap: 8, alignItems: "center" }}
                      onClick={() => setArtistModalName(name)}>
                      <ArtistPortrait name={name} imageURL={entry?.imageURL} seed={entry?.artworkSeed || name} size={132} />
                      <span className="serif-tile" style={{width:"100%", overflow:"hidden", whiteSpace:"nowrap", textOverflow:"ellipsis"}}>{name}</span>
                    </button>;
                  })}
                </div>
              </section>
            )}
            {library.shelves.map((shelf) => {
              const shelfAlbums = shelf.albumIds
                .map((id) => library.albums.find((a) => a.id === id))
                .filter((a): a is AlbumItem => Boolean(a));
              if (shelfAlbums.length === 0) return null;

              return (
                <div key={shelf.id} style={{ display: "flex", flexDirection: "column", gap: "12px" }}>
                  <div className="screen-pad" style={{ display: "flex", alignItems: "center", gap: "8px" }}>
                    <h2 className="serif-title2" style={{ overflow: "hidden", textOverflow: "ellipsis", whiteSpace: "nowrap" }}>
                      {shelf.name}
                    </h2>
                    {shelf.moodTag && (
                      <span
                        className="mono-label"
                        style={{
                          fontSize: "0.62rem",
                          fontWeight: 600,
                          color: "var(--accent)",
                          background: "color-mix(in srgb, var(--tape) 62%, transparent)",
                          padding: "2px 6px",
                          borderRadius: "2px",
                          whiteSpace: "nowrap",
                        }}
                      >
                        [ {shelf.moodTag.toUpperCase()} ]
                      </span>
                    )}
                    <span style={{ flex: 1 }} />
                    <button
                      type="button"
                      className="btn-plain"
                      onClick={() => { rememberScreen("root"); setSubView({ type: "shelf", shelfId: shelf.id }); window.scrollTo(0, 0); }}
                      style={{ display: "inline-flex", alignItems: "center", gap: "4px", fontSize: "0.85rem", color: "var(--ink-secondary)", whiteSpace: "nowrap" }}
                    >
                      See all <ArrowRight size={13} />
                    </button>
                  </div>
                  <div className="shelf-scroll">
                    {shelfAlbums.map((album) => (
                      <AlbumTile
                        key={album.id}
                        album={album}
                        onClick={() => openSavedAlbum(album.id)}
                      />
                    ))}
                  </div>
                </div>
              );
            })}

            {library.songs.length > 0 && (
              <div style={{ display: "flex", flexDirection: "column", gap: "12px" }}>
                <div className="screen-pad">
                  <h2 className="serif-title2">Songs</h2>
                </div>
                <div className="shelf-scroll">

                  {library.songs.map((song) => (
                    <div
                      key={song.id}

                      className="paper-card"

                      style={{
                        display: "flex",
                        alignItems: "center",
                        gap: "10px",
                        padding: "8px 12px",
                        flexShrink: 0,
                        cursor: "pointer",
                        textAlign: "left",
                      }}
                    >
<button className="btn-plain" style={{flexShrink:0}} aria-label={"Open details for " + song.title} onClick={() => setSongModalId(song.id)}>                      <CoverArtwork
                        title={song.title}
                        artist={song.artistName}
                        artworkURL={song.artworkURL}
                        seed={song.artworkSeed}
                        size={40}
                        radius={5}
                      /></button>
                      <div style={{ maxWidth: "150px" }}>
                        <div className="serif-tile" style={{ whiteSpace: "nowrap", overflow: "hidden", textOverflow: "ellipsis" }}>
                          <button className="btn-plain" style={{textAlign:"left",maxWidth:"100%",overflow:"hidden",textOverflow:"ellipsis"}} aria-label={"Play " + song.title} onClick={() => playOnSpotify(song.title, song.artistName, song.spotifyURI)}>{song.title}</button>
                        </div>
                        <div style={{ fontSize: "0.72rem", color: "var(--ink-secondary)", whiteSpace: "nowrap", overflow: "hidden", textOverflow: "ellipsis" }}>
                          {song.artistName}
                        </div>
                      </div>
</div>
                  ))}
                </div>
              </div>
            )}
            <TagRow home tags={allTags} selected={searchTags} onChange={setTagSelection}
              onBrowse={() => {
                setSearchQuery("");
                setSearchScope("crate");
                setTab("search");
                window.scrollTo(0, 0);
              }} />
          </>
        )}
      </div>
    );
  };

  const renderAllAlbumsView = () => {
    const albumTags = Array.from(new Set(library.albums.flatMap((a) => a.tags))).sort();
    const selected = albumSelection.filter(tag => albumTags.includes(tag));
    const filtered = library.albums
      .filter(a => matchesTags(a.tags, selected))
      .sort((a, b) => {
        switch (sortOption) {
          case "dateAdded":
            return b.addedAt.localeCompare(a.addedAt);
          case "dateDiscovered":
            return (b.discoveredAt ?? "").localeCompare(a.discoveredAt ?? "");
          case "rating":
            return b.rating - a.rating || b.addedAt.localeCompare(a.addedAt);
          case "artist":
            return a.artistName.localeCompare(b.artistName) || a.releaseYear - b.releaseYear;
          case "releaseYear":
            return b.releaseYear - a.releaseYear || a.title.localeCompare(b.title);
          case "title":
            return a.title.localeCompare(b.title);
        }
      });
    if (albumsReversed) filtered.reverse();

    const groupsByMonth = sortOption === "dateAdded" || sortOption === "dateDiscovered";
    const grouped: Array<{ title: string; items: AlbumItem[] }> = [];
    if (groupsByMonth) {
      const map = new Map<string, AlbumItem[]>();
      for (const album of filtered) {
        const date = sortOption === "dateDiscovered" ? album.discoveredAt : album.addedAt;
        const key = date ? formatMonthYear(date, sortOption === "dateDiscovered" ? "UTC" : undefined) : "Discovery date unknown";
        if (!map.has(key)) map.set(key, []);
        map.get(key)!.push(album);
      }
      for (const [title, items] of map.entries()) {
        grouped.push({ title, items });
      }
    }

    const renderListOrGrid = (items: AlbumItem[]) =>
      displayMode === "grid" ? (
        <div className="album-grid">
          {items.map((album) => (
            <button
              key={album.id}
              type="button"
              className="btn-plain"
              onClick={() => openSavedAlbum(album.id)}
              style={{ textAlign: "left", display: "flex", flexDirection: "column", gap: "7px", minWidth: 0 }}
            >
              <CoverArtwork
                title={album.title}
                artist={album.artistName}
                artworkURL={album.artworkURL}
                seed={album.artworkSeed}
                radius={6}
                shadow
              />
              <div style={{ minWidth: 0, width: "100%" }}>
                <div className="serif-tile" style={{ whiteSpace: "nowrap", overflow: "hidden", textOverflow: "ellipsis" }}>
                  {album.title}
                </div>
                <div style={{ fontSize: "0.78rem", color: "var(--ink-secondary)", whiteSpace: "nowrap", overflow: "hidden", textOverflow: "ellipsis" }}>
                  {album.artistName}
                </div>
                <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginTop: "3px" }}>
                  <CompactStars rating={album.rating} size={10} />
                </div>
              </div>
            </button>
          ))}
        </div>
      ) : (
        <div style={{ display: "flex", flexDirection: "column" }}>
          {items.map((album, idx) => (
            <button
              key={album.id}
              type="button"
              className="btn-plain"
              onClick={() => openSavedAlbum(album.id)}
              style={{
                display: "flex",
                alignItems: "center",
                gap: "12px",
                padding: "10px 0",
                borderBottom: idx < items.length - 1 ? "1px solid var(--rule)" : "none",
                textAlign: "left",
              }}
            >
              <CoverArtwork
                title={album.title}
                artist={album.artistName}
                artworkURL={album.artworkURL}
                seed={album.artworkSeed}
                size={54}
                radius={5}
              />
              <div style={{ minWidth: 0, flex: 1 }}>
                <div className="serif-tile" style={{ whiteSpace: "nowrap", overflow: "hidden", textOverflow: "ellipsis" }}>
                  {album.title}
                </div>
                <div style={{ fontSize: "0.78rem", color: "var(--ink-secondary)" }}>
                  {album.artistName} {album.releaseYear > 0 ? `· ${album.releaseYear}` : ""}
                </div>
              </div>
              <CompactStars rating={album.rating} accent size={10} />
            </button>
          ))}
        </div>
      );

    return (
      <div className="screen-pad" style={{ display: "flex", flexDirection: "column", gap: "18px" }}>
        <div>
          <button
            type="button"
            className="btn-icon-circle"
            onClick={() => {
              const main = document.querySelector<HTMLElement>("main[data-swipe]");
              const top = main && backLayers.get(main)?.get("root")?.top;
              setSubView({ type: "root" });
              requestAnimationFrame(() => window.scrollTo(0, top ?? 0));
            }}
            data-crate-back="root" aria-label="Back"
            style={{ marginBottom: "14px" }}
          >
            <ChevronLeft size={19} />
          </button>
          <div style={{ display: "flex", alignItems: "center", gap: "8px" }}>
            <span className="small-caps-label">{tab === "deck" ? "On Deck" : "Core"}</span>
            <span style={{ width: "26px", height: "9px", background: "var(--tape)", transform: "rotate(-2deg)", display: "inline-block" }} />
          </div>
          <h1 className="serif-display" style={{ marginTop: "4px" }}>All Albums</h1>
          <div style={{ fontSize: "0.86rem", color: "var(--ink-secondary)", marginTop: "3px" }}>
            {filtered.length} {filtered.length === 1 ? "album" : "albums"}
          </div>
        </div>

        {/* Sort, Tag Filter, Grid/List toggle */}
        <div style={{ display: "flex", alignItems: "center", gap: "8px", flexWrap: "wrap" }}>
          <select
            className="crate-select"
            aria-label="Sort albums"
            value={sortOption}
            onChange={(e) => { setSortOption(e.target.value as SortOption); setAlbumsReversed(false); }}
            style={{ width: "auto", borderRadius: "999px", padding: "6px 12px", fontSize: "0.78rem", color: "var(--accent)", fontWeight: 500 }}
          >
            <option value="dateAdded">Date added</option>
            <option value="releaseYear">Release date</option>
            <option value="dateDiscovered">Discovered</option>
            <option value="rating">Rating</option>
            <option value="artist">Artist</option>
            <option value="title">Title</option>
          </select>
          <button type="button" className="btn-plain" aria-label="Reverse sort order"
            aria-pressed={albumsReversed} title="Reverse sort order"
            style={{ display: "grid", placeItems: "center", width: 40, height: 40, color: "var(--accent)" }}
            onClick={() => setAlbumsReversed(value => !value)}>
            {(["artist", "title"].includes(sortOption) !== albumsReversed)
              ? <ArrowUp size={19} /> : <ArrowDown size={19} />}
          </button>
          <span style={{ flex: 1 }} />

          <div style={{ display: "inline-flex", background: "var(--paper-sunken)", padding: "3px", borderRadius: "999px", gap: "2px" }}>
            <button
              type="button"
              className="btn-plain"
              aria-label="Grid view"
              onClick={() => setDisplayMode("grid")}
              style={{
                width: "30px",
                height: "26px",
                borderRadius: "999px",
                display: "inline-flex",
                alignItems: "center",
                justifyContent: "center",
                background: displayMode === "grid" ? "var(--accent)" : "transparent",
                color: displayMode === "grid" ? "#fff" : "var(--ink-secondary)",
              }}
            >
              <LayoutGrid size={14} />
            </button>
            <button
              type="button"
              className="btn-plain"
              aria-label="List view"
              onClick={() => setDisplayMode("list")}
              style={{
                width: "30px",
                height: "26px",
                borderRadius: "999px",
                display: "inline-flex",
                alignItems: "center",
                justifyContent: "center",
                background: displayMode === "list" ? "var(--accent)" : "transparent",
                color: displayMode === "list" ? "#fff" : "var(--ink-secondary)",
              }}
            >
              <List size={14} />
            </button>
          </div>
        </div>

        <TagRow tags={albumTags} selected={selected} onChange={setAlbumSelection} />
        {!filtered.length ? (
          <p>No albums match these tags.</p>
        ) : groupsByMonth ? (
          grouped.map((group) => (
            <div key={group.title} style={{ display: "flex", flexDirection: "column", gap: "14px" }}>
              <SectionRuleHeader title={group.title} />
              {renderListOrGrid(group.items)}
            </div>
          ))
        ) : (
          renderListOrGrid(filtered)
        )}
      </div>
    );
  };

  const renderShelvesTab = () => (
    <div className="screen-pad" style={{ display: "flex", flexDirection: "column", gap: "18px" }}>
      <div style={{ display: "flex", alignItems: "flex-end", justifyContent: "space-between" }}>
        <div>
          <div className="small-caps-label">Curated Collections</div>
          <h1 className="serif-display" style={{ marginTop: "4px" }}>Shelves</h1>
        </div>
        <button
          type="button"
          className="btn-primary"
          style={{ padding: "8px 14px", fontSize: "0.82rem" }}
          onClick={() => setShelfEditorTarget({ open: true, shelf: null })}
        >
          <Plus size={14} /> New shelf
        </button>
      </div>

      {library.shelves.length === 0 ? (
        <div className="paper-card" style={{ padding: "28px 20px", textAlign: "center", display: "flex", flexDirection: "column", alignItems: "center", gap: "8px" }}>
          <BookOpen size={30} color="var(--ink-tertiary)" />
          <div className="serif-headline">No shelves yet</div>
          <div style={{ fontSize: "0.86rem", color: "var(--ink-secondary)" }}>
            Group albums by mood, season, or anything personal—like “Late Night” or “Desert Island”.
          </div>
        </div>
      ) : (
        <div style={{ display: "flex", flexDirection: "column", gap: "14px" }}>
          {library.shelves.map((shelf) => {
            const shelfAlbums = shelf.albumIds
              .map((id) => library.albums.find((a) => a.id === id))
              .filter((a): a is AlbumItem => Boolean(a));
            return (
              <button
                key={shelf.id}
                type="button"
                className="paper-card"
                onClick={() => { rememberScreen("root"); setSubView({ type: "shelf", shelfId: shelf.id }); window.scrollTo(0, 0); }}
                style={{
                  padding: "16px",
                  textAlign: "left",
                  display: "flex",
                  flexDirection: "column",
                  gap: "12px",
                  cursor: "pointer",
                  width: "100%",
                }}
              >
                <div style={{ display: "flex", justifyContent: "space-between", alignItems: "flex-start", gap: "10px" }}>
                  <div>
                    <div style={{ display: "flex", alignItems: "center", gap: "8px", flexWrap: "wrap" }}>
                      <span className="serif-headline">{shelf.name}</span>
                      {shelf.moodTag && (
                        <span
                          className="mono-label"
                          style={{
                            fontSize: "0.62rem",
                            fontWeight: 600,
                            color: "var(--accent)",
                            background: "color-mix(in srgb, var(--tape) 65%, transparent)",
                            padding: "2px 6px",
                            borderRadius: "2px",
                          }}
                        >
                          {shelf.moodTag.toUpperCase()}
                        </span>
                      )}
                    </div>
                    {shelf.summary && (
                      <div style={{ fontSize: "0.8rem", color: "var(--ink-secondary)", marginTop: "3px" }}>
                        {shelf.summary}
                      </div>
                    )}
                  </div>
                  <span
                    className="mono-label"
                    style={{
                      fontSize: "0.74rem",
                      color: "var(--ink-secondary)",
                      background: "var(--paper-sunken)",
                      padding: "3px 9px",
                      borderRadius: "999px",
                    }}
                  >
                    {shelfAlbums.length}
                  </span>
                </div>

                {shelfAlbums.length === 0 ? (
                  <div style={{ fontSize: "0.78rem", color: "var(--ink-tertiary)" }}>
                    Empty shelf · tap to add records
                  </div>
                ) : (
                  <div style={{ display: "flex", alignItems: "center", gap: "8px" }}>
                    {shelfAlbums.slice(0, 4).map((a) => (
                      <CoverArtwork
                        key={a.id}
                        title={a.title}
                        artist={a.artistName}
                        artworkURL={a.artworkURL}
                        seed={a.artworkSeed}
                        size={60}
                        radius={4}
                      />
                    ))}
                    <span style={{ flex: 1 }} />
                    <ChevronRight size={15} color="var(--ink-tertiary)" />
                  </div>
                )}
              </button>
            );
          })}
        </div>
      )}
    </div>
  );

  const renderShelfDetailView = (shelf: ShelfItem) => {
    const shelfAlbums = shelf.albumIds
      .map((id) => library.albums.find((a) => a.id === id))
      .filter((a): a is AlbumItem => Boolean(a));

    return (
      <div className="screen-pad" style={{ display: "flex", flexDirection: "column", gap: "18px" }}>
        <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
          <button
            type="button"
            className="btn-icon-circle"
            onClick={() => {
              const main = document.querySelector<HTMLElement>("main[data-swipe]");
              const top = main && backLayers.get(main)?.get("root")?.top;
              setSubView({ type: "root" });
              requestAnimationFrame(() => window.scrollTo(0, top ?? 0));
            }}
            data-crate-back="root" aria-label="Back"
          >
            <ChevronLeft size={19} />
          </button>
          <div style={{ display: "flex", gap: "8px" }}>
            <button
              type="button"
              className="btn-outline"
              style={{ padding: "6px 12px", fontSize: "0.8rem" }}
              onClick={() => setShelfEditorTarget({ open: true, shelf })}
            >
              Edit
            </button>
            <button
              type="button"
              className="btn-icon-circle"
              aria-label="Delete shelf"
              onClick={() => {
                if (window.confirm(`Delete shelf “${shelf.name}”? Your albums will stay in your Crate.`)) {
                  deleteShelf(shelf.id);
                }
              }}
            >
              <Trash2 size={15} color="var(--accent)" />
            </button>
          </div>
        </div>

        <div style={{ display: "flex", flexDirection: "column", gap: "6px" }}>
          {shelf.moodTag && (
            <div>
              <TapeTag text={shelf.moodTag.toLowerCase()} />
            </div>
          )}
          <h1 className="serif-display">{shelf.name}</h1>
          {shelf.summary && (
            <p className="serif-note" style={{ margin: 0, color: "var(--ink-secondary)" }}>
              {shelf.summary}
            </p>
          )}
          <div style={{ fontSize: "0.78rem", color: "var(--ink-tertiary)" }}>
            {shelfAlbums.length} {shelfAlbums.length === 1 ? "album" : "albums"}
          </div>
        </div>

        <div>
          <button
            type="button"
            className="btn-outline"
            onClick={() => setShelfPickerShelfId(shelf.id)}
          >
            <Plus size={14} /> Add or remove albums
          </button>
        </div>

        {shelfAlbums.length === 0 ? (
          <div style={{ padding: "40px 0", textAlign: "center", color: "var(--ink-secondary)", fontSize: "0.9rem" }}>
            This shelf is empty. Pick albums from your Crate to place here.
          </div>
        ) : (
          <>
            <SectionRuleHeader title="On this shelf" />
            <div className="album-grid">
              {shelfAlbums.map((album) => (
                <button
                  key={album.id}
                  type="button"
                  className="btn-plain"
                  onClick={() => openSavedAlbum(album.id)}
                  style={{ textAlign: "left", display: "flex", flexDirection: "column", gap: "6px", minWidth: 0 }}
                >
                  <CoverArtwork
                    title={album.title}
                    artist={album.artistName}
                    artworkURL={album.artworkURL}
                    seed={album.artworkSeed}
                    radius={6}
                    shadow
                  />
                  <div className="serif-tile" style={{ whiteSpace: "nowrap", overflow: "hidden", textOverflow: "ellipsis", width: "100%" }}>
                    {album.title}
                  </div>
                  <div style={{ fontSize: "0.78rem", color: "var(--ink-secondary)", whiteSpace: "nowrap", overflow: "hidden", textOverflow: "ellipsis", width: "100%" }}>
                    {album.artistName}
                  </div>
                  <CompactStars rating={album.rating} size={10} />
                </button>
              ))}
            </div>
          </>
        )}
      </div>
    );
  };

  function chooseSearchResult(item: SpotifyCatalogItem) {
    if (item.kind === "song") {
      void playOnSpotify(item.title, item.artistName, item.spotifyURI);
      return;
    }
    searchPosition.current = window.scrollY;
    rememberScreen(item.kind === "album" ? "record" : "collection");
    setSearchDetail(item);
    window.scrollTo(0, 0);
  }

  const renderSearchTab = () => {
    if (searchDetail) return <section className="sp-screen">
      <SpotifyRows key={searchDetail.id} kind="search" detail={searchDetail}
        play={playOnSpotify} cache={spotifyCache} library={library} busy={!!hydratingId}
        add={item => openSpotifyItemForAdd(item, "Found on Spotify")} open={() => {}}
        returnToSearch={() => {
          setSearchDetail(null);
          requestAnimationFrame(() => window.scrollTo(0, searchPosition.current));
        }} />
    </section>;
    const q = searchQuery.trim().toLowerCase();
    const hasTags = searchTags.length > 0;
    const matchingAlbums = library.albums.filter((a) => {
      const tagOk = matchesTags(a.tags, searchTags);
      if (!q) return tagOk;
      return (
        tagOk &&
        (a.title.toLowerCase().includes(q) ||
          a.artistName.toLowerCase().includes(q) ||
          a.notes.toLowerCase().includes(q) ||
          a.tags.some((t) => t.includes(q)))
      );
    });

    const matchingSongs = library.songs.filter((s) => {
      const tagOk = matchesTags(s.tags, searchTags);
      if (!q) return hasTags && tagOk;
      return (
        tagOk &&
        (s.title.toLowerCase().includes(q) ||
          s.artistName.toLowerCase().includes(q) ||
          s.albumTitle.toLowerCase().includes(q) || s.tags.some((tag) => tag.includes(q)))
      );
    });

    const matchingAlbumTracks = !q
      ? []
      : library.albums.flatMap((album) =>
          matchesTags(album.tags, searchTags)
            ? album.tracks
                .filter((t) => t.title.toLowerCase().includes(q))
                .map((track) => ({ track, album }))
            : []
        );

    const artistQuery = searchKey(q);
    const matchingArtists = artistNames.filter((name) => {
      if (hasTags) {
        const key = name.toLowerCase();
        const saved = artistEntries.get(key);
        const byArtist = (item: AlbumItem | SongItem) =>
          item.artistName.trim().toLowerCase() === key && matchesTags(item.tags, searchTags);
        if (!(saved && matchesTags(saved.tags, searchTags)) &&
            !library.albums.some(byArtist) && !library.songs.some(byArtist)) return false;
      }
      if (!q) return hasTags;
      return searchKey(name).includes(artistQuery) || library.artists.some(
        (artist) => artist.name.toLowerCase() === name.toLowerCase() && artist.tags.some((tag) => tag.includes(q))
      );
    });
    const topArtist = q && matchingArtists.find(name => searchKey(name) === artistQuery);
    const otherArtists = matchingArtists.filter(name => name !== topArtist);

    return (
      <div className="screen-pad" style={{ display: "flex", flexDirection: "column", gap: "18px" }}>
        <h1 className="serif-display">Search</h1>

        <div
          className="paper-card"
          style={{
            borderRadius: "999px",
            display: "flex",
            alignItems: "center",
            gap: "10px",
            padding: "10px 14px",
          }}
        >
          <Search size={17} color="var(--ink-secondary)" />
          <input
            type="search"
            value={searchQuery}
            onChange={(e) => setSearchQuery(e.target.value)}
            placeholder={
              searchScope === "crate"
                ? "Search albums, songs, artists, notes…"
                : "Search Spotify albums, artists, songs…"
            }
            style={{
              flex: 1,
              border: "none",
              background: "transparent",
              color: "var(--ink)",
              font: "inherit",
              outline: "none",
            }}
          />
          {searchQuery && (
            <button type="button" className="btn-plain" onClick={() => setSearchQuery("")} aria-label="Clear">
              <X size={16} color="var(--ink-tertiary)" />
            </button>
          )}
        </div>

        <div className="segmented">
          <button
            type="button"
            className={`segmented-btn ${searchScope === "crate" ? "active" : ""}`}
            onClick={() => setSearchScope("crate")}
          >
            In my Crate
          </button>
          <button
            type="button"
            className={`segmented-btn ${searchScope === "spotify" ? "active" : ""}`}
            onClick={() => setSearchScope("spotify")}
          >
            On Spotify
          </button>
        </div>

        {searchScope === "crate" ? (
          <>
            <TagRow tags={allTags} selected={searchTags} onChange={setTagSelection} />
            {searchTags.length === 1 && (
              <div style={{ display: "flex", alignItems: "center", gap: 12, flexWrap: "wrap" }}>
                <span style={{ fontSize: "0.85rem" }}>#{searchTags[0]}</span>
                <TagActions tag={searchTags[0]} tags={allTags} onChange={changeTag} />
              </div>
            )}
            {!q && !hasTags ? (
              <>
                {!allTags.length && <small>Tags you add to albums, artists, or songs will appear here.</small>}
                {library.albums.length > 0 && (
                  <div style={{ display: "flex", flexDirection: "column", gap: "10px" }}>
                    <SectionRuleHeader title="Recent in Your Crate" />
                    {library.albums.slice(0, 4).map((album) => (
                      <button
                        key={album.id}
                        type="button"
                        className="btn-plain"
                        onClick={() => openSavedAlbum(album.id)}
                        style={{ display: "flex", alignItems: "center", gap: "12px", padding: "4px 0", textAlign: "left" }}
                      >
                        <CoverArtwork title={album.title} artist={album.artistName} artworkURL={album.artworkURL} seed={album.artworkSeed} size={48} radius={5} />
                        <div style={{ flex: 1, minWidth: 0 }}>
                          <div className="serif-tile" style={{ whiteSpace: "nowrap", overflow: "hidden", textOverflow: "ellipsis" }}>{album.title}</div>
                          <div style={{ fontSize: "0.78rem", color: "var(--ink-secondary)" }}>{album.artistName}</div>
                        </div>
                        <CompactStars rating={album.rating} accent size={11} />
                      </button>
                    ))}
                  </div>
                )}
              </>
            ) : (
              <>
                {matchingAlbums.length === 0 &&
                matchingSongs.length === 0 &&
                matchingAlbumTracks.length === 0 &&
                matchingArtists.length === 0 ? (
                  <div style={{ textAlign: "center", padding: "32px 0", display: "flex", flexDirection: "column", alignItems: "center", gap: "12px" }}>
                    <div className="serif-headline">
                      Nothing in your Crate matches “{searchQuery || searchTags.join(" + ")}”
                    </div>
                    <button
                      type="button"
                      className="btn-outline"
                      onClick={() => setSearchScope("spotify")}
                    >
                      Search on Spotify instead
                    </button>
                  </div>
                ) : (
                  <>
                    {topArtist && (
                      <div style={{ display: "flex", flexDirection: "column", gap: "10px" }}>
                        <SectionRuleHeader title="Top result" />
                        {renderArtist(topArtist)}
                      </div>
                    )}
                    {matchingAlbums.length > 0 && (
                      <div style={{ display: "flex", flexDirection: "column", gap: "10px" }}>
                        <SectionRuleHeader title="Albums" />
                        {matchingAlbums.map((album) => (
                          <button
                            key={album.id}
                            type="button"
                            className="btn-plain"
                            onClick={() => openSavedAlbum(album.id)}
                            style={{ display: "flex", alignItems: "center", gap: "12px", padding: "4px 0", textAlign: "left" }}
                          >
                            <CoverArtwork title={album.title} artist={album.artistName} artworkURL={album.artworkURL} seed={album.artworkSeed} size={48} radius={5} />
                            <div style={{ flex: 1, minWidth: 0 }}>
                              <div className="serif-tile" style={{ whiteSpace: "nowrap", overflow: "hidden", textOverflow: "ellipsis" }}>{album.title}</div>
                              <div style={{ fontSize: "0.78rem", color: "var(--ink-secondary)" }}>{album.artistName}</div>
                            </div>
                            <CompactStars rating={album.rating} accent size={11} />
                          </button>
                        ))}
                      </div>
                    )}

                    {(matchingSongs.length > 0 || matchingAlbumTracks.length > 0) && (
                      <div style={{ display: "flex", flexDirection: "column", gap: "10px" }}>
                        <SectionRuleHeader title="Songs" />
                        {matchingSongs.map((song) => (
                          <div
                            key={song.id}

                            className="btn-plain"

                            style={{ display: "flex", alignItems: "center", gap: "12px", padding: "4px 0", textAlign: "left" }}
                          >
<button className="btn-plain" style={{flexShrink:0}} aria-label={"Open details for " + song.title} onClick={() => setSongModalId(song.id)}>                            <CoverArtwork title={song.title} artist={song.artistName} artworkURL={song.artworkURL} seed={song.artworkSeed} size={44} radius={4} /></button>
                            <div style={{ flex: 1, minWidth: 0 }}>
                              <div className="serif-tile"><button className="btn-plain" style={{textAlign:"left",maxWidth:"100%",overflow:"hidden",textOverflow:"ellipsis"}} aria-label={"Play " + song.title} onClick={() => playOnSpotify(song.title, song.artistName, song.spotifyURI)}>{song.title}</button></div>
                              <div style={{ fontSize: "0.78rem", color: "var(--ink-secondary)" }}>
                                {song.albumTitle ? `from ${song.albumTitle}` : song.artistName}
                              </div>
                            </div>
                            {song.isFavorite && <Heart size={13} fill="var(--accent)" stroke="var(--accent)" />}
</div>
                        ))}
                        {matchingAlbumTracks.map(({ track, album }) => (
                          <div
                            key={track.id}

                            className="btn-plain"

                            style={{ display: "flex", alignItems: "center", gap: "12px", padding: "4px 0", textAlign: "left" }}
                          >
<button className="btn-plain" style={{flexShrink:0}} aria-label={"Open details for " + track.title} onClick={() => openSavedAlbum(album.id)}>                            <CoverArtwork title={album.title} artist={album.artistName} artworkURL={album.artworkURL} seed={album.artworkSeed} size={44} radius={4} /></button>
                            <div style={{ flex: 1, minWidth: 0 }}>
                              <div className="serif-tile"><button className="btn-plain" style={{textAlign:"left",maxWidth:"100%",overflow:"hidden",textOverflow:"ellipsis"}} aria-label={"Play " + track.title} onClick={() => playOnSpotify(track.title, album.artistName, track.spotifyURI)}>{track.title}</button></div>
                              <div style={{ fontSize: "0.78rem", color: "var(--ink-secondary)" }}>from {album.title}</div>
                            </div>
                            {track.isFavorite && <Heart size={13} fill="var(--accent)" stroke="var(--accent)" />}
</div>
                        ))}
                      </div>
                    )}

                    {otherArtists.length > 0 && (
                      <div style={{ display: "flex", flexDirection: "column", gap: "10px" }}>
                        <SectionRuleHeader title="Artists" />
                        {otherArtists.map(renderArtist)}
                      </div>
                    )}
                  </>
                )}
              </>
            )}
          </>
        ) : (
          <div style={{ display: "flex", flexDirection: "column", gap: "12px" }}>
            {searchingSpotify ? (
              <div style={{ padding: "32px 0", textAlign: "center", fontSize: "0.86rem", color: "var(--ink-secondary)" }}>
                Searching Spotify…
              </div>
            ) : !searchQuery.trim() ? (
              <div style={{ padding: "32px 0", textAlign: "center", color: "var(--ink-secondary)", fontSize: "0.88rem" }}>
                Type an album, artist, or song name to add it to your Crate.
              </div>
            ) : spotifyResults.length === 0 ? (
              <div style={{ padding: "24px 0", textAlign: "center", color: "var(--ink-secondary)", fontSize: "0.88rem" }}>
                No Spotify results for “{searchQuery}”.
              </div>
            ) : (
              spotifyResults.map(item => (
                <div key={item.kind + item.id} style={{display:"flex",alignItems:"center",gap:12}}>
                  <button className="btn-plain sp-item" type="button"
                    aria-label={(item.kind === "song" ? "Play " : "Open " + item.kind + " ") + item.title}
                    onClick={() => chooseSearchResult(item)}>
                    {item.kind === "artist" ?
                      <ArtistPortrait name={item.title} imageURL={item.artworkURL} seed={item.artworkSeed} size={48} /> :
                      <CoverArtwork title={item.title} artist={item.artistName} artworkURL={item.artworkURL} seed={item.artworkSeed} size={48} radius={5} />}
                    <span className="sp-copy">{item.title}
                      <small style={{ display:"block", color:"var(--ink-secondary)", font:"13px/1.5 system-ui" }}>
                        {item.kind === "artist" ? "Artist" : item.artistName + " · " + item.kind}
                      </small>
                    </span>
                    {item.kind === "song" ? <Play size={15}/> : <ChevronRight size={16}/>}
                  </button>
                  <button type="button" className="btn-outline" disabled={hydratingId !== null}
                    aria-label={"Add " + item.title + " to Crate"}
                    onClick={() => openSpotifyItemForAdd(item, "Found on Spotify")}>
                    <Plus size={13}/> {hydratingId === item.id ? "…" : "Add"}
                  </button>
                </div>
              ))
            )}
          </div>
        )}
      </div>
    );
  };

  const renderProfileTab = () => (
    <div className="screen-pad" style={{ display: "flex", flexDirection: "column", gap: "22px" }}>
      <div>
        <div className="small-caps-label">Your Archive</div>
        <h1 className="serif-display" style={{ marginTop: "4px" }}>Profile</h1>
      </div>

      {/* Stats */}
      <div style={{ display: "flex", flexDirection: "column", gap: "12px" }}>
        <SectionRuleHeader title="Collection Summary" />
        <div
          className="paper-card"
          style={{ display: "grid", gridTemplateColumns: "repeat(4, 1fr)", padding: "14px 6px", textAlign: "center" }}
        >
          {[
            { v: library.albums.length, l: "Albums" },
            { v: library.shelves.length, l: "Shelves" },
            { v: artistNames.length, l: "Artists" },
            { v: favoriteTrackCount, l: "Favorites" },
          ].map((s) => (
            <div key={s.l}>
              <div className="serif-title2">{s.v}</div>
              <div style={{ fontSize: "0.7rem", color: "var(--ink-secondary)" }}>{s.l}</div>
            </div>
          ))}
        </div>
      </div>

      <section style={{ display: "grid", gap: 10 }}>
        <SectionRuleHeader title="Library settings" />
        <label className="paper-card" style={{ display: "flex", alignItems: "center", gap: 16, padding: 16 }}>
          <span style={{ flex: 1 }}>
            <strong>Automatically save artists</strong>
            <span style={{ display: "block", marginTop: 5, color: "var(--ink-secondary)", fontSize: "0.85rem", lineHeight: 1.5 }}>
              When you add an album or song, save its artists to the same library. Applies to future saves only.
            </span>
          </span>
          <input type="checkbox" role="switch" aria-label="Automatically save artists"
            style={{ width: 24, height: 24, accentColor: "var(--accent)" }}
            checked={!!me?.autoSaveArtists} disabled={savingPreference}
            onChange={e => changeAutoSave(e.target.checked)} />
        </label>
      </section>

      {/* Appearance */}
      <div style={{ display: "flex", flexDirection: "column", gap: "10px" }}>
        <SectionRuleHeader title="Appearance" />
        <div className="segmented">
          {(
            [
              { id: "system", label: "System" },
              { id: "light", label: "Warm Paper" },
              { id: "dark", label: "Listening Room" },
            ] as const
          ).map((opt) => (
            <button
              key={opt.id}
              type="button"
              className={`segmented-btn ${theme === opt.id ? "active" : ""}`}
              onClick={() => setTheme(opt.id)}
            >
              {opt.label}
            </button>
          ))}
        </div>
        <div style={{ fontSize: "0.78rem", color: "var(--ink-secondary)" }}>
          Warm Paper is the default editorial look; Listening Room uses warm espresso tones for late-night browsing.
        </div>
      </div>

      {/* Spotify Account */}
      <div style={{ display: "flex", flexDirection: "column", gap: "10px" }}>
        <SectionRuleHeader title="Spotify Account" />
        <div className="paper-card" style={{ padding: "14px", display: "flex", flexDirection: "column", gap: "12px" }}>
          <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between", gap: "10px" }}>
            <div style={{ display: "flex", alignItems: "center", gap: "10px" }}>
              <ArtistPortrait
                name={me?.user?.displayName || "S"}
                imageURL={me?.user?.avatarUrl}
                seed={me?.user?.userId || "user"}
                size={40}
              />
              <div>
                <div className="serif-tile">{me?.user?.displayName}</div>
                <div style={{ fontSize: "0.75rem", color: "var(--ink-secondary)" }}>
                  Synced privately to MongoDB Atlas
                </div>
              </div>
            </div>
            <span style={{ width: "9px", height: "9px", borderRadius: "999px", background: "#2ea043" }} />
          </div>

          <div style={{ display: "flex", gap: "10px" }}>
            <button
              type="button"
              className="btn-outline"
              style={{ flex: 1, fontSize: "0.82rem", padding: "8px 12px" }}
              onClick={refreshNowPlaying}
            >
              <RefreshCw size={13} /> Refresh Now Playing
            </button>
            <button
              type="button"
              className="btn-plain"
              onClick={async () => {
                spotifyCache.clear();
                const result = await fetch("/api/auth/logout", { method: "POST" });
                if (!result.ok) { showToast("Couldn’t sign out"); return; }
                await forgetArchive();
                window.location.reload();
              }}
              style={{
                padding: "8px 14px",
                borderRadius: "999px",
                background: "var(--paper-sunken)",
                color: "var(--ink-secondary)",
                fontSize: "0.82rem",
                fontWeight: 500,
                display: "inline-flex",
                alignItems: "center",
                gap: "5px",
              }}
            >
              <LogOut size={13} /> Sign out
            </button>
          </div>
        </div>
      </div>

      {/* Install on iPhone tip */}
      <div style={{ display: "flex", flexDirection: "column", gap: "10px" }}>
        <SectionRuleHeader title="Install as an App" />
        <div className="paper-card" style={{ padding: "14px", display: "flex", alignItems: "flex-start", gap: "12px" }}>
          <Share size={18} color="var(--accent)" style={{ flexShrink: 0, marginTop: "2px" }} />
          <div style={{ fontSize: "0.82rem", color: "var(--ink-secondary)", lineHeight: 1.45 }}>
            On iPhone Safari, tap <strong>Share → Add to Home Screen</strong> to open Crate full-screen with its own icon and no browser bar.
          </div>
        </div>
      </div>

      {/* Library Data */}
      <div style={{ display: "flex", flexDirection: "column", gap: "10px" }}>
        <SectionRuleHeader title="Library Data" />
        <div className="paper-card" style={{ overflow: "hidden" }}>
          <a
            href="/api/library/export"
            download="Crate-Library.json"
            style={{
              display: "flex",
              alignItems: "center",
              justifyContent: "space-between",
              padding: "14px",
              color: "var(--ink)",
              textDecoration: "none",
              fontSize: "0.9rem",
              fontWeight: 500,
              borderBottom: "1px solid var(--rule)",
            }}
          >
            <span style={{ display: "inline-flex", alignItems: "center", gap: "10px" }}>
              <Download size={16} /> Export Library as JSON
            </span>
            <ChevronRight size={15} color="var(--ink-tertiary)" />
          </a>

          {me?.user && (
            <ClearLibrary key={me.user.userId} archive={archive} user={me.user} onCleared={() => {
              setSnapshot(undefined);
              setLibrary({ albums: [], artists: [], songs: [], shelves: [] });
              void forgetArchive();
              showToast("Cleared Core and On Deck");
            }} />
          )}
        </div>
      </div>
    </div>
  );

  // Determine main body content
  const mainBody = (() => {
    if (activeAlbum) {
      return (
        <AlbumDetailView
          key={activeAlbum.id}
          album={activeAlbum}
          moveButton={moveButton("albums", activeAlbum)}
          shelves={library.shelves}
          onBack={backFromAlbum}
          onOpenArtist={(name) => setArtistModalName(name)}
          onPlay={playOnSpotify}
          onBrowseTag={browseTag}
          onUpdateAlbum={updateAlbum}
          onDeleteAlbum={deleteAlbum}
          onToggleShelf={toggleAlbumOnShelf}
          onCreateShelf={(name) => createShelf(name)}
        />
      );
    }
    if (subView.type === "allArtists") {
      const filtered = artistNames.filter(name => name.toLowerCase().includes(artistFilter.trim().toLowerCase()));
      return (
        <div className="screen-pad" style={{ display: "grid", gap: 12 }}>
          <button data-crate-back="root" className="btn-plain" style={{ justifySelf: "start" }} onClick={() => {
              const main = document.querySelector<HTMLElement>("main[data-swipe]");
              const top = main && backLayers.get(main)?.get("root")?.top;
              setSubView({ type: "root" });
              requestAnimationFrame(() => window.scrollTo(0, top ?? 0));
            }}>
            <ChevronLeft size={15} /> Library
          </button>
          <h1 className="serif-display">All Artists</h1>
          <label className="sp-find">
            <Search size={17} />
            <input type="search" aria-label="Find an artist" placeholder="Find an artist" value={artistFilter}
              onChange={event => setArtistFilter(event.target.value)} />
          </label>
          {filtered.length ? filtered.map(renderArtist) : <p>No matching artists.</p>}

        </div>
      );
    }
    if (subView.type === "allAlbums") {
      return renderAllAlbumsView();
    }
    if (activeShelf) {
      return renderShelfDetailView(activeShelf);
    }
    if (tab === "library" || tab === "deck") return renderLibraryTab();
    if (tab === "shelves") return renderShelvesTab();
    if (tab === "spotify") return <SpotifyBrowser linkButton={linkButton} linkBox={linkBox} play={playOnSpotify} cache={spotifyCache} library={library} busy={!!hydratingId} add={item => openSpotifyItemForAdd(item, "Spotify Library")} />;
    if (tab === "search") return renderSearchTab();
    return renderProfileTab();
  })();

  const pickerShelf = shelfPickerShelfId
    ? library.shelves.find((s) => s.id === shelfPickerShelfId) ?? null
    : null;

  return (
    <div className="crate-shell" inert={loadingAuth} aria-busy={loadingAuth}>
      <SwipeMain>{mainBody}</SwipeMain>

      {/* Bottom Tab Bar */}
      <nav className="tab-bar" aria-label="Main navigation">
        <div className="tab-bar-inner">
          {(
            [
              { id: "library", label: "Core", icon: Disc3 },
              { id: "deck", label: "On Deck", icon: Layers },
              { id: "shelves", label: "Shelves", icon: BookOpen },
              { id: "spotify", label: "Spotify", icon: Radio },
              { id: "search", label: "Search", icon: Search },
              { id: "profile", label: "Profile", icon: User },
            ] as const
          ).map(({ id, label, icon: Icon }) => (
            <button
              key={id}
              type="button"
              aria-current={tab === id ? "page" : undefined}
              className={`tab-btn ${tab === id ? "active" : ""}`}
              onClick={() => {
                const main = document.querySelector<HTMLElement>("main[data-swipe]");
                if (main && tab !== id) backLayers.delete(main);
                setSearchDetail(null);
                if (tab !== id) setAlbumSelection([]);
                setTab(id);
                setSubView({ type: "root" });
                window.scrollTo({ top: 0, behavior: "smooth" });
              }}
            >
              <Icon size={21} strokeWidth={tab === id ? 2.2 : 1.7} />
              <span>{label}</span>
            </button>
          ))}
        </div>
      </nav>

      {artistTip && !addDraft && (
        <dialog className="clear-library" aria-labelledby="artist-tip-title"
          ref={node => { if (node && !node.open) node.showModal(); }}
          onClose={() => setArtistTip(false)}>
          <h2 id="artist-tip-title" className="serif-title2" style={{ marginTop: 16 }}>Saved to your library</h2>
          <p>Adding an album or song won’t automatically save its artists. You can turn this on in <strong>Profile → Library settings</strong>.</p>
          <button type="button" className="btn-primary" style={{ width: "100%", minHeight: 44 }}
            onClick={() => setArtistTip(false)}>Got it</button>
        </dialog>
      )}

      {/* Modals */}
      {addDraft && (
        <AddToCrateModal
          draft={addDraft}
          shelves={library.shelves}
          existingAlbums={archive.albums}
          existingArtists={archive.artists}
          existingSongs={archive.songs}
          allTags={allTags}
          onClose={() => setAddDraft(null)}
          onCreateShelf={(name) => createShelf(name)}
          onSaveAlbum={saveAlbum}
          onSaveArtist={saveArtist}
          onSaveSong={saveSong}
        />
      )}

      {artistModalName && (
        <ArtistCardModal onPlay={playOnSpotify}
          artistName={artistModalName}
          artistEntry={activeArtistEntry}
          moveButton={activeArtistEntry && moveButton("artists", activeArtistEntry)}
          albums={library.albums}
          songs={library.songs}
          onClose={() => setArtistModalName(null)}
          onOpenAlbum={(album) => openSavedAlbum(album.id)}
          onSaveNewArtist={async (name) => {
            setArtistModalName(null);
            setAddDraft({ ...blankDraft("artist"), artistName: name, artworkSeed: name });
          }}
          onBrowseTag={browseTag}
          onUpdateArtist={updateArtist}
          onOpenInSpotify={openInSpotify}
        />
      )}

      {activeSongModal && (
        <SongCardModal
          song={activeSongModal}
          moveButton={moveButton("songs", activeSongModal)}
          onClose={() => setSongModalId(null)}
          onBrowseTag={browseTag}
          onUpdateSong={updateSong}
          onDeleteSong={deleteSong}
          onPlay={playOnSpotify}
        />
      )}

      {shelfEditorTarget.open && (
        <ShelfEditorModal
          shelf={shelfEditorTarget.shelf}
          onClose={() => setShelfEditorTarget({ open: false, shelf: null })}
          onSave={async (payload) => {
            if (shelfEditorTarget.shelf) {
              await updateShelf(shelfEditorTarget.shelf.id, payload);
            } else {
              await createShelf(payload.name, payload.moodTag, payload.summary);
            }
          }}
        />
      )}

      {pickerShelf && (
        <div className="sheet-backdrop" onClick={() => setShelfPickerShelfId(null)}>
          <div className="sheet-panel" onClick={(e) => e.stopPropagation()}>
            <div className="sheet-grab" />
            <div style={{ padding: "8px 20px 12px", display: "flex", justifyContent: "space-between", alignItems: "center" }}>
              <h3 className="serif-title2">{pickerShelf.name}</h3>
              <button
                type="button"
                className="btn-plain"
                style={{ color: "var(--accent)", fontWeight: 600 }}
                onClick={() => setShelfPickerShelfId(null)}
              >
                Done
              </button>
            </div>
            <div className="sheet-scroll">
              {library.albums.map((album) => {
                const included = pickerShelf.albumIds.includes(album.id);
                return (
                  <button
                    key={album.id}
                    type="button"
                    className="btn-plain"
                    onClick={() => toggleAlbumOnShelf(pickerShelf, album.id)}
                    style={{
                      width: "100%",
                      display: "flex",
                      alignItems: "center",
                      gap: "12px",
                      padding: "10px 0",
                      borderBottom: "1px solid var(--rule)",
                      textAlign: "left",
                    }}
                  >
                    <CoverArtwork title={album.title} artist={album.artistName} artworkURL={album.artworkURL} seed={album.artworkSeed} size={44} radius={4} />
                    <div style={{ flex: 1, minWidth: 0 }}>
                      <div className="serif-tile" style={{ whiteSpace: "nowrap", overflow: "hidden", textOverflow: "ellipsis" }}>{album.title}</div>
                      <div style={{ fontSize: "0.78rem", color: "var(--ink-secondary)" }}>{album.artistName}</div>
                    </div>
                    {included ? (
                      <Check size={19} color="var(--accent)" />
                    ) : (
                      <Plus size={19} color="var(--ink-tertiary)" />
                    )}
                  </button>
                );
              })}
            </div>
          </div>
        </div>
      )}

      {toast && <div className="crate-toast">{toast}</div>}
    </div>
  );
}

// MARK: - Horizontal Album Shelf Tile

function AlbumTile({ album, onClick }: { album: AlbumItem; onClick: () => void }) {
  return (
    <button
      type="button"
      className="btn-plain"
      onClick={onClick}
      style={{ width: "132px", flexShrink: 0, textAlign: "left", display: "flex", flexDirection: "column", gap: "6px" }}
    >
      <CoverArtwork
        title={album.title}
        artist={album.artistName}
        artworkURL={album.artworkURL}
        seed={album.artworkSeed}
        size={132}
        radius={5}
        shadow
      />
      <div style={{ width: "100%" }}>
        <div className="serif-tile" style={{ whiteSpace: "nowrap", overflow: "hidden", textOverflow: "ellipsis" }}>
          {album.title}
        </div>
        <div style={{ fontSize: "0.78rem", color: "var(--ink-secondary)", whiteSpace: "nowrap", overflow: "hidden", textOverflow: "ellipsis" }}>
          {album.artistName}
        </div>
        <div style={{ marginTop: "2px" }}>
          <CompactStars rating={album.rating} size={9.5} />
        </div>
      </div>
    </button>
  );
}

// MARK: - Editorial Welcome / Spotify Sign-In Screen

function WelcomeSignInScreen({
  me,
  authError,
  onCopyRedirect,
  toast,
}: {
  me: MeResponse | null;
  authError: string | null;
  onCopyRedirect: (uri: string) => void;
  toast: string | null;
}) {
  const ready = Boolean(me?.configured.mongo && me?.configured.spotify);

  return (
    <div className="crate-shell">
      <main
        className="crate-container screen-pad"
        style={{
          display: "flex",
          flexDirection: "column",
          justifyContent: "center",
          gap: "24px",
          paddingTop: "40px",
          paddingBottom: "40px",
        }}
      >
        <div style={{ textAlign: "center" }}>
          <div className="small-caps-label" style={{ letterSpacing: "0.22em", marginBottom: "14px" }}>
            CRATE · PRIVATE ARCHIVE
          </div>
          <VinylSleeve
            title="Your Crate"
            artist="Personal Canon"
            seed="crate-welcome-record"
          />
        </div>

        <div style={{ textAlign: "center", display: "flex", flexDirection: "column", gap: "10px" }}>
          <h1 className="serif-display">A quiet shelf for the music you actually love.</h1>
          <p className="serif-note" style={{ margin: 0, color: "var(--ink-secondary)" }}>
            Hand-curated albums, personal ratings, liner notes, and custom shelves—connected to Spotify without the algorithmic noise.
          </p>
        </div>

        {authError && (
          <div
            className="paper-card"
            style={{
              padding: "12px 14px",
              fontSize: "0.82rem",
              color: "var(--accent)",
              borderColor: "var(--accent)",
            }}
          >
            Sign-in didn&apos;t complete ({authError}). Make sure your Spotify account is added under User Management in the Spotify Developer Dashboard and that the Redirect URI matches.
          </div>
        )}

        {ready ? (
          <div style={{ display: "flex", flexDirection: "column", gap: "12px" }}>
            <a
              href="/api/auth/spotify/login"
              className="btn-primary"
              style={{ width: "100%", padding: "14px", fontSize: "0.98rem" }}
            >
              Sign in with Spotify
            </a>
            <div style={{ textAlign: "center", fontSize: "0.76rem", color: "var(--ink-tertiary)" }}>
              Your library is private to your Spotify account. On iPhone Safari, tap Share → Add to Home Screen for the full-screen app experience.
            </div>
          </div>
        ) : (
          <div className="paper-card" style={{ padding: "16px", display: "flex", flexDirection: "column", gap: "10px" }}>
            <SectionRuleHeader title="Finish Vercel Setup" />
            <div style={{ fontSize: "0.82rem", color: "var(--ink-secondary)", lineHeight: 1.5 }}>
              Add these Environment Variables in Vercel Project Settings, then redeploy:
            </div>
            <ul style={{ margin: 0, paddingLeft: "18px", fontSize: "0.78rem", color: "var(--ink-secondary)", lineHeight: 1.65 }}>
              <li>
                <code className="mono-label">MONGODB_URI</code> {me?.configured.mongo ? "✓" : "(missing)"}
              </li>
              <li>
                <code className="mono-label">SPOTIFY_CLIENT_ID</code> &amp; <code className="mono-label">SPOTIFY_CLIENT_SECRET</code>{" "}
                {me?.configured.spotify ? "✓" : "(missing)"}
              </li>
              <li>
                <code className="mono-label">SESSION_SECRET</code> (any random string)
              </li>
            </ul>
            {me?.redirectUri && (
              <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between", gap: "8px", paddingTop: "4px" }}>
                <div style={{ minWidth: 0 }}>
                  <div style={{ fontSize: "0.65rem", color: "var(--ink-tertiary)", letterSpacing: "0.1em", textTransform: "uppercase" }}>
                    Spotify Redirect URI
                  </div>
                  <code className="mono-label" style={{ fontSize: "0.72rem", wordBreak: "break-all" }}>
                    {me.redirectUri}
                  </code>
                </div>
                <button
                  type="button"
                  className="btn-outline"
                  style={{ padding: "5px 10px", fontSize: "0.74rem" }}
                  onClick={() => onCopyRedirect(me.redirectUri)}
                >
                  <Copy size={12} /> Copy
                </button>
              </div>
            )}
          </div>
        )}
      </main>
      {toast && <div className="crate-toast">{toast}</div>}
    </div>
  );
}


function TagActions({ tag, tags, onChange }: {
  tag: string;
  tags: string[];
  onChange: (tag: string, replacement: string | null) => Promise<void>;
}) {
  const [busy, setBusy] = useState(false);
  async function apply(next: string | null) {
    setBusy(true);
    try {
      await onChange(tag, next);
    } finally {
      setBusy(false);
    }
  }
  return (
    <>
      <button className="btn-plain" disabled={busy} onClick={() => {
        const next = window.prompt("Rename this tag across your library", tag)?.trim().toLowerCase();
        if (!next || next === tag) return;
        if (tags.includes(next) && !window.confirm(`Merge “${tag}” into “${next}”?`)) return;
        void apply(next);
      }}>Rename</button>
      <button className="btn-plain" disabled={busy} onClick={() => {
        if (window.confirm(`Remove “${tag}” from all albums, artists and songs? Your music will stay in Crate.`)) {
          void apply(null);
        }
      }}>Remove</button>
    </>
  );
}

type SpotifyShelf = { id: string; title: string; owner: string; artworkURL?: string };
type SpotifyPage = { items: SpotifyCatalogItem[]; playlists: SpotifyShelf[]; next: string | null };
type SpotifyCache = Map<string, { page: SpotifyPage; expires: number }>;
type PlayMusic = (title: string, artist: string, uri?: string | null) => void;

function AlbumPlay({ item, play }: { item: SpotifyCatalogItem; play: PlayMusic }) {
  return <button type="button" className="btn-primary" onClick={() => play(item.title, item.artistName, item.spotifyURI)}>
    <Play size={14} fill="currentColor" /> Play on Spotify
  </button>;
}

type BrowseProps = { play: PlayMusic; cache: SpotifyCache; library: LibraryPayload; add: (item: SpotifyCatalogItem) => Promise<void>; busy: boolean };

function SpotifyBrowser({linkButton, linkBox, ...props}: BrowseProps & {linkButton: React.ReactNode; linkBox: React.ReactNode}) {
  const sections = { artists: "Artists", albums: "Albums", songs: "Liked Songs", playlists: "Playlists" };
  const [kind, select] = useState("artists");
  const [playlist, open] = useState<SpotifyShelf | null>(null);
  const playlistScroll = useRef(0);
  const header = <>
    <div style={{display:"flex",alignItems:"center",justifyContent:"space-between",gap:8,flexWrap:"wrap",marginBottom:16}}>
      <h1 className="serif-display" style={{margin:0}}>Spotify</h1>
      {linkButton}
    </div>
    {linkBox}
    <div className="sp-sections" role="group" aria-label="Spotify library">
      {Object.entries(sections).map(([key, label]) =>
        <button key={key} aria-pressed={kind === key} className="btn-plain"
          onClick={() => select(key)}>{label}</button>)}
    </div>
  </>;
  return <section className="sp-screen">
    <div hidden={!!playlist}>
      <SpotifyRows key={kind} {...props} header={header} kind={kind} open={p => {
        playlistScroll.current = window.scrollY;
        open(p);
      }} />
    </div>
    {playlist && <>
      <SpotifyBack label="Playlists" back={() => {
        open(null);
        requestAnimationFrame(() => window.scrollTo(0, playlistScroll.current));
      }} />
      <h1 className="serif-display">{playlist.title}</h1>
      <SpotifyRows {...props} kind="items" playlist={playlist.id} open={open} />
    </>}
  </section>;
}

function SpotifyBack({ label, back, layer = "collection" }: { layer?: string; label: string; back: () => void }) {
  return <button type="button" data-crate-back={layer} className="btn-plain sp-back" onClick={back} aria-label={"Back to " + label}>
    <ChevronLeft size={19} /><span>{label}</span>
  </button>;
}

function SpotifyRows({ detail, returnToSearch, header, parentName, play, cache, library, add, busy, kind, playlist = "", artist = "", group = "album", open }: BrowseProps & {
  detail?: SpotifyCatalogItem; returnToSearch?: () => void;
  header?: React.ReactNode; parentName?: string;
  kind: string; playlist?: string; artist?: string; group?: string; open: (p: SpotifyShelf) => void;
}): React.ReactElement {
  const [performer, setPerformer] = useState<SpotifyCatalogItem | null>(detail?.kind === "artist" ? detail : null);
  const [category, setCategory] = useState("album");
  const cacheKey = JSON.stringify([kind, playlist, artist, group]);
  const [initial] = useState(() => {
    const hit = cache.get(cacheKey);
    return hit && hit.expires > Date.now() ? hit.page : null;
  });
  const [page, setPage] = useState<SpotifyPage>(initial ?? { items: [], playlists: [], next: null });
  const [visible, show] = useState(60);
  const [request, navigate] = useState({ cursor: "", skip: !!initial || !!detail });
  const [loading, setLoading] = useState(!initial);
  const [error, fail] = useState(0);
  const [addError, setAddError] = useState(false);
  const saved = useMemo(() => new Map([...library.albums, ...library.artists, ...library.songs]
    .map(x => [x.spotifyID, x.onDeck ? "On Deck" : "Core"] as const)), [library]);
  useEffect(() => {
    if (request.skip) return;
    const controller = new AbortController();
    const params = new URLSearchParams({ kind, playlist, artist, group, cursor: request.cursor });
    fetch("/api/spotify/library?" + params, { signal: controller.signal, cache: "no-store" })
      .then(async res => {
        if (!res.ok) { if (!controller.signal.aborted) fail(res.status); return; }
        const data: SpotifyPage = await res.json();
        if (!controller.signal.aborted) setPage(old => ({
          items: old.items.concat(data.items), playlists: old.playlists.concat(data.playlists), next: data.next,
        }));
      }).catch(() => { if (!controller.signal.aborted) fail(502); })
      .finally(() => { if (!controller.signal.aborted) setLoading(false); });
    return () => controller.abort();
  }, [kind, playlist, artist, group, request]);
  useEffect(() => {
    if (page === initial || (!page.items.length && !page.playlists.length)) return;
    cache.delete(cacheKey);
    cache.set(cacheKey, { page, expires: Date.now() + 180000 });
    if (cache.size > 10) cache.delete(cache.keys().next().value!);
  }, [cache, cacheKey, page, initial]);
  const load = (cursor: string) => { fail(0); setLoading(true); navigate({ cursor, skip: false }); };
  const restricted = playlist && (error === 403 || error === 404);
  const reconnect = !restricted && (error === 401 || error === 403);
  const [sort, setSort] = useState(kind === "releases" ? "date" : "default");
  const [reversed, setReversed] = useState(false);
  const [grid, setGrid] = useState(false);
  const [filter, setFilter] = useState("");
  const [album, setAlbum] = useState<SpotifyCatalogItem | null>(detail?.kind === "album" ? detail : null);
  const position = useRef(0);
  const query = filter.trim().toLowerCase();
  const scan = reversed || !!query || sort !== "default";
  useEffect(() => {
    const cursor = page.next;
    if ((!scan && kind !== "artists") || !cursor || loading || error || album || performer) return;
    const timer = window.setTimeout(() => {
      setLoading(true);
      navigate({ cursor, skip: false });
    }, kind === "artists" ? 0 : 80);
    return () => window.clearTimeout(timer);
  }, [kind, scan, page.next, loading, error, album, performer]);

  const waitingForEnd = kind === "artists" && reversed && sort === "default" && !!page.next;
  const results = useMemo(() => {
    const rows: (SpotifyCatalogItem | SpotifyShelf)[] = kind === "playlists" ? page.playlists : page.items;
    return browseMusic(rows, query, sort, reversed);
  }, [query, sort, page, kind, reversed]);
  function action(item: SpotifyCatalogItem) {
    return saved.has(item.id) ? <small className="sp-saved">✓ {saved.get(item.id)}</small> :
      <button className="btn-outline" disabled={busy} aria-label={"Add " + item.title + " to Crate"}
        onClick={() => { setAddError(false); add(item).catch(() => setAddError(true)); }}>+ Add</button>;
  }
  if (performer) {
    const artistHeader = <>
      <SpotifyBack label={detail ? "Search" : "Artists"} back={() => {
        if (returnToSearch) return returnToSearch();
        setPerformer(null);
        setAddError(false);
        requestAnimationFrame(() => window.scrollTo(0, position.current));
      }} />
      <header className="sp-record">
        <ArtistPortrait name={performer.title} imageURL={performer.artworkURL} seed={performer.artworkSeed} size={104} />
        <h1>{performer.title}</h1>
        {action(performer)}
        {addError && <small role="alert">Couldn’t open this artist. Try again.</small>}
      </header>
      <div className="sp-sections sp-categories" role="group" aria-label="Release type">
        {Object.entries({ album: "Albums", single: "Singles & EPs", compilation: "Compilations", appears_on: "Appears on" })
          .map(([key, label]) => <button key={key} aria-pressed={category === key}
            className="btn-plain" onClick={() => setCategory(key)}>{label}</button>)}
      </div>
    </>;
    return <SpotifyRows play={play} cache={cache} key={category} library={library} add={add} busy={busy} kind="releases"
      header={artistHeader} parentName={performer.title} artist={performer.id} group={category} open={open} />;
  }
  if (album) return <SpotifyRecord parentName={detail ? "Search" : parentName ?? "Albums"} play={play} item={album} action={action} failed={addError} back={() => {
    if (returnToSearch) return returnToSearch();
    setAlbum(null);
    setAddError(false);
    requestAnimationFrame(() => window.scrollTo(0, position.current));
  }} />;
  const dated = kind === "songs" || kind === "albums";
  return <div className="sp-browser">
    {header}
    <label className="sp-find"><Search size={17} />
      <input type="search" aria-label="Search this collection" placeholder="Find in this collection" value={filter} onChange={e => setFilter(e.target.value)} />
    </label>
    <div className="sp-tools">
      <select aria-label="Sort collection" style={{ marginRight: 0 }} value={sort}
        onChange={e => { setSort(e.target.value); setReversed(false); }}>
        <option value="default">{dated || kind === "artists" ? "Recently added" : "Spotify order"}</option>
        {kind === "releases" && <option value="date">Release date</option>}
        {(dated || kind === "items") && <option value="year">Release year</option>}
        <option value="title">{kind === "artists" ? "Alphabetical" : "Title"}</option>
        {kind !== "artists" && <option value="artist">{kind === "playlists" ? "Creator" : "Artist"}</option>}
      </select>
      <button type="button" className="btn-plain" style={{ marginRight: "auto", color: "var(--accent)", flexShrink: 0 }}
        aria-label="Reverse sort order" aria-pressed={reversed} title="Reverse sort order"
        onClick={() => setReversed(value => !value)}>
        {(sort === "default" || sort === "year") !== reversed ? <ArrowDown size={19}/> : <ArrowUp size={19}/>}
      </button>
      <button className="btn-plain" aria-label="List view" aria-pressed={!grid} onClick={() => setGrid(false)}><List size={20}/></button>
      <button className="btn-plain" aria-label="Grid view" aria-pressed={grid} onClick={() => setGrid(true)}><LayoutGrid size={18}/></button>
    </div>
    {scan && (loading || page.next) && !error && <small role="status">{query ? "Searching…" : "Loading collection…"} {results.length}</small>}
    <div className={grid ? "sp-rows sp-grid" : "sp-rows"}>
      {!waitingForEnd && results.slice(0, visible).map((item, index) => {
        const catalog = "kind" in item;
        const canOpen = !catalog || item.kind === "album" || item.kind === "artist";
        const subtitle = !catalog ? item.owner : item.kind === "artist" ? "Following" :
          item.artistName + (item.releaseYear ? " · " + item.releaseYear : "");
        const summary = <>
          <span className="sp-art" style={{ borderRadius: catalog && item.kind === "artist" ? "50%" : 5,
            backgroundImage: item.artworkURL ? 'url("' + item.artworkURL + '")' : undefined }}>
            {!item.artworkURL && <Disc3 size={26}/>}
          </span>
          <span className="sp-copy">{item.title}<small>{subtitle}</small></span>
        </>;
        return <article key={item.id + ":" + index}>
          {canOpen ? <button className="btn-plain sp-item" onClick={() => {
            rememberScreen("kind" in item && item.kind === "album" ? "record" : "collection");
            position.current = window.scrollY;
            setAddError(false);
            if (!("kind" in item)) open(item);
            else if (item.kind === "artist") {
              setCategory("album");
              setPerformer(item);
            } else setAlbum(item);
            window.scrollTo(0, 0);
          }}>{summary}</button> : <button className="btn-plain sp-item" aria-label={"Play " + item.title}
            onClick={() => { if ("kind" in item) play(item.title, item.artistName, item.spotifyURI); }}>{summary}</button>}
          {catalog ? action(item) : !grid && <ChevronRight size={16}/>}
        </article>;
      })}
    </div>
    {addError && <p role="alert">Couldn’t open this item. Try again.</p>}
    {!waitingForEnd && results.length > visible && <button className="btn-outline" onClick={() => show(n => n + 60)}>Show more</button>}
    {loading ? (!scan && !page.items.length && <p role="status">Loading Spotify…</p>) : error ? <section role="alert">
      {restricted ? "Spotify limits access to this playlist’s tracks." : reconnect ?
        <a href="/api/auth/spotify/login">Reconnect Spotify to allow library access</a> :
        <><p>{error === 429 ? "Spotify is busy. Wait a moment before retrying." : "Couldn’t load your Spotify library."}</p>
        <button className="btn-outline" onClick={() => load(request.cursor)}>Retry</button></>}
    </section> : page.next ? scan || kind === "artists" || results.length > visible ? null : <button className="btn-outline" onClick={() => load(page.next!)}>Load more</button>
      : !results.length && <p>{query ? "No matches in this collection." : "No available music in this section."}</p>}
  </div>;
}

function browseMusic(rows: (SpotifyCatalogItem | SpotifyShelf)[], query: string, sort: string, reversed: boolean) {
  const artist = (x: SpotifyCatalogItem | SpotifyShelf) => "kind" in x ? x.artistName : x.owner;
  const date = (x: SpotifyCatalogItem | SpotifyShelf) => "kind" in x ? x.releaseDate || String(x.releaseYear || "") : "";
  const year = (x: SpotifyCatalogItem | SpotifyShelf) => "kind" in x ? x.releaseYear : 0;
  const collator = new Intl.Collator(undefined, { sensitivity: "base", numeric: true });
  const matches = rows.filter(x => [x.title, artist(x), "kind" in x ? x.albumTitle : ""].join(" ").toLowerCase().includes(query));
  if (sort !== "default") matches.sort((a,b) => {
    if (sort === "date") {
      const left = date(a), right = date(b);
      if (!left || !right) return (Number(!left) - Number(!right)) * (reversed ? -1 : 1);
      if (left !== right) return left < right ? -1 : 1;
    }
    const primary = sort === "artist" ? collator.compare(artist(a), artist(b)) : sort === "year" ? year(b) - year(a) : 0;
    return primary || collator.compare(a.title, b.title);
  });
  return reversed ? matches.reverse() : matches;
}

function SpotifyRecord({ parentName, item, action, back, failed, play }: {
  parentName: string;
  play: PlayMusic;
  item: SpotifyCatalogItem; action: (x: SpotifyCatalogItem) => React.ReactNode; back: () => void; failed: boolean;
}) {
  const [full, setFull] = useState<SpotifyCatalogItem | null>(null);
  const [error, setError] = useState(false);
  const [attempt, retry] = useState(0);
  useEffect(() => {
    const controller = new AbortController();
    fetch("/api/spotify/hydrate?kind=album&id=" + encodeURIComponent(item.id), { signal: controller.signal })
      .then(async response => {
        if (!response.ok) throw new Error();
        const data = await response.json();
        if (!controller.signal.aborted) setFull(data);
      }).catch(() => { if (!controller.signal.aborted) setError(true); });
    return () => controller.abort();
  }, [item.id, attempt]);
  return <section className="sp-browser">
    <SpotifyBack layer="record" label={parentName} back={back} />
    <header className="sp-record">
      <CoverArtwork title={item.title} artist={item.artistName} artworkURL={item.artworkURL} seed={item.artworkSeed} size={176} radius={6} />
      <h1>{item.title}</h1>
      <small>{item.artistName}{item.releaseYear ? " · " + item.releaseYear : ""}{full && " · " + full.tracks.length + (full.tracks.length === 1 ? " track" : " tracks")}</small>
      <div style={{display:"flex",gap:10,alignItems:"center",flexWrap:"wrap",justifyContent:"center"}}>
        <AlbumPlay item={item} play={play} />
        {full && action(full)}
      </div>
    </header>
    {failed && <p role="alert">Couldn’t open this item. Try again.</p>}
    {error ? <button className="btn-outline" onClick={() => { setError(false); retry(n => n + 1); }}>Retry loading tracks</button> :
      !full ? <p role="status">Loading tracks…</p> : !full.tracks.length ? <p>No tracks available.</p> :
      full.tracks.map((track, i) => <div className="sp-track" key={i}>
        <small>{i+1}</small><span><button className="btn-plain" style={{textAlign:"left",minHeight:32}} aria-label={"Play " + track.title}
                onClick={() => play(track.title, item.artistName, track.id ? "spotify:track:" + track.id : null)}>{track.title}</button></span><small>{formatDuration(track.durationSeconds)}</small>
        {track.id && action({ ...full, kind: "song", id: track.id, title: track.title, albumID: full.id,
          albumTitle: full.title, spotifyURI: "spotify:track:" + track.id, durationSeconds: track.durationSeconds, tracks: [] })}
      </div>)}
  </section>;
}

// Route a deliberate edge swipe through the visible screen's existing Back action.
// Retain only the parent views of the current navigation path, in memory.
type BackLayer = { view: HTMLElement; top: number; offsets: number[] };
const backLayers = new WeakMap<HTMLElement, Map<string, BackLayer>>();
function rememberScreen(key: string) {
  const main = document.querySelector<HTMLElement>("main[data-swipe]");
  if (!main || window.matchMedia("(prefers-reduced-motion: reduce)").matches) return;
  const layers = backLayers.get(main) ?? new Map<string, BackLayer>();
  const view = main.cloneNode(true) as HTMLElement;
  view.removeAttribute("data-swipe");
  view.removeAttribute("style");
  view.querySelectorAll("[id]").forEach(node => node.removeAttribute("id"));
  const offsets = Array.from(main.querySelectorAll(".shelf-scroll"), node => node.scrollLeft);
  layers.set(key, { view, top: window.scrollY, offsets });
  backLayers.set(main, layers);
}

function installEdgeBack(main: HTMLElement) {
  let start: { x: number; y: number; at: number; button: HTMLButtonElement } | null = null;
  let dragging = false;
  const standalone = window.matchMedia("(display-mode: standalone)").matches ||
    (navigator as Navigator & { standalone?: boolean }).standalone;
  const reduced = window.matchMedia("(prefers-reduced-motion: reduce)");
  const blocked = () => main.closest("[inert]") || document.querySelector("dialog[open], .sheet-backdrop");
  const visibleBack = () => Array.from(main.querySelectorAll<HTMLButtonElement>(
    'button[data-crate-back], button[aria-label="Back"]'
  )).find(button => !button.disabled && button.getClientRects().length > 0);

  let layer: HTMLDivElement | null = null;
  let settling = false;
  let timer = 0;
  let frame = 0;
  let width = 1;
  let lastX = 0;
  let lastTime = 0;
  let velocity = 0;

  function reveal(button: HTMLButtonElement) {
    width = main.clientWidth || window.innerWidth;
    const parent = backLayers.get(main)?.get(button.dataset.crateBack || "saved");
    layer = document.createElement("div");
    layer.inert = true;
    layer.setAttribute("aria-hidden", "true");
    layer.style.cssText = "position:fixed;inset:0;overflow:hidden;pointer-events:none;background:var(--paper);z-index:1;will-change:transform";
    if (parent) {
      layer.append(parent.view);
      parent.view.style.transform = "translateY(-" + parent.top + "px)";
    }
    main.before(layer);
    if (parent) parent.view.querySelectorAll(".shelf-scroll").forEach((node,i) => {
      node.scrollLeft = parent.offsets[i] || 0;
    });
    main.style.background = "var(--paper)";
    main.style.boxShadow = "-5px 0 24px rgba(0,0,0,.14)";
    main.style.willChange = "transform";
  }
  function draw(x: number) {
    if (!layer) return;
    const offset = Math.max(0, Math.min(width, x));
    main.style.transform = "translate3d(" + offset + "px,0,0)";
    layer.style.transform = "translate3d(" + ((offset - width) * .24) + "px,0,0)";
  }
  function reset() {
    window.clearTimeout(timer);
    window.cancelAnimationFrame(frame);
    if (layer) {
      layer.remove();
      layer = null;
      for (const prop of ["transition","transform","background","box-shadow","will-change","pointer-events"])
        main.style.removeProperty(prop);
    }
    settling = dragging = false;
    start = null;
  }
  function settle(commit: boolean) {
    if (settling) return;
    const button = start?.button;
    const complete = () => {
      if (commit && button && !blocked() && button === visibleBack()) {
        button.click();
        if (layer) {
          // Keep the preview in place until React and scroll restoration have finished.
          frame = window.requestAnimationFrame(() => {
            frame = window.requestAnimationFrame(reset);
          });
          return;
        }
      }
      reset();
    };
    settling = true;
    start = null;
    if (!layer || reduced.matches) return complete();
    main.style.pointerEvents = "none";
    const remaining = commit ? width - lastX : lastX;
    const ms = Math.round(Math.max(115, Math.min(265, remaining / Math.max(1.25, Math.abs(velocity)))));
    main.style.transition = layer.style.transition = "transform " + ms + "ms cubic-bezier(.2,.75,.25,1)";
    draw(commit ? width : 0);
    timer = window.setTimeout(complete, ms + 15);
  }
  function cancel() { settle(false); }
  function begin(event: TouchEvent) {
    if (settling) return;
    if (dragging) return cancel();
    reset();
    if (event.touches.length !== 1 || event.defaultPrevented) return;
    const point = event.touches[0];
    // Leave Safari's outermost strip to its browser history gesture.
    if (point.clientX > (standalone ? 32 : 48) || (!standalone && point.clientX < 18)) return;
    if (blocked() || (window.visualViewport?.scale ?? 1) > 1) return;
    if (!(event.target instanceof Element) ||
        event.target.closest("input,textarea,select,[contenteditable],.shelf-scroll,[role=slider]")) return;
    const button = visibleBack();
    lastTime = event.timeStamp;
    lastX = velocity = 0;
    if (button) start = { x: point.clientX, y: point.clientY, at: event.timeStamp, button };
  }
  function move(event: TouchEvent) {
    if (!start) return;
    if (event.touches.length !== 1 || !event.cancelable) return cancel();
    const dx = event.touches[0].clientX - start.x;
    const dy = Math.abs(event.touches[0].clientY - start.y);
    if (!dragging && Math.max(Math.abs(dx), dy) < 8) return;
    if (!dragging && (dx <= 0 || dx < dy * 1.4)) return reset();
    event.preventDefault();
    if (!dragging && !reduced.matches) reveal(start.button);
    dragging = true;
    velocity = (dx - lastX) / Math.max(1, event.timeStamp - lastTime);
    lastTime = event.timeStamp;
    lastX = dx;
    draw(dx);
  }
  function finish(event: TouchEvent) {
    if (settling) return;
    if (!start || !dragging || event.touches.length || !event.changedTouches.length) return cancel();
    if (event.cancelable) event.preventDefault();
    const dx = event.changedTouches[0].clientX - start.x;
    const dy = Math.abs(event.changedTouches[0].clientY - start.y);
    if (event.timeStamp - lastTime > 90) velocity = 0;
    const far = dx >= Math.min(150, window.innerWidth * .34);
    const flick = dx >= 44 && velocity >= .48;
    settle(dx >= dy * 1.2 && velocity > -.35 && (far || flick));
  }
  main.addEventListener("touchstart", begin, { passive: true });
  main.addEventListener("touchmove", move, { passive: false });
  main.addEventListener("touchend", finish, { passive: false });
  main.addEventListener("touchcancel", cancel);
  return () => {
    reset();
    main.removeEventListener("touchstart", begin);
    main.removeEventListener("touchmove", move);
    main.removeEventListener("touchend", finish);
    main.removeEventListener("touchcancel", cancel);
  };
}

function SwipeMain({ children }: { children: React.ReactNode }) {
  const main = useRef<HTMLElement>(null);
  useEffect(() => {
    if (main.current) return installEdgeBack(main.current);
  }, []);
  return <main data-swipe="" ref={main} className="crate-container">{children}</main>;
}
