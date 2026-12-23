"use client";

import React, { useState } from "react";
import {
  ChevronLeft,
  ChevronRight,
  Heart,
  MoreHorizontal,
  Play,
  Plus,
  Trash2,
} from "lucide-react";
import {
  formatCatalog,
  formatDuration,
  formatShortDate,
  formatTotalMinutes,
  paletteForSeed,
  toDateInputValue,
} from "@/lib/format";
import type { AlbumItem, ShelfItem, TrackItem } from "@/lib/types";
import {
  DiscoveredStamp,
  InteractiveStars,
  SectionRuleHeader,
  StickyRatingNote,
  TapeTag,
  VinylSleeve,
} from "./EditorialUI";

export function AlbumDetailView({
  album,
  shelves,
  onBack,
  onOpenArtist,
  onPlay,
  onUpdateAlbum,
  onDeleteAlbum,
  onToggleShelf,
  onCreateShelf,
}: {
  album: AlbumItem;
  shelves: ShelfItem[];
  onBack: () => void;
  onOpenArtist: (artistName: string) => void;
  onPlay: (title: string, artist: string, spotifyURI?: string | null) => void;
  onUpdateAlbum: (id: string, patch: Partial<AlbumItem>) => Promise<void>;
  onDeleteAlbum: (id: string) => Promise<void>;
  onToggleShelf: (shelf: ShelfItem, albumId: string) => Promise<void>;
  onCreateShelf: (name: string) => Promise<ShelfItem | null>;
}) {
  const [showShelfSheet, setShowShelfSheet] = useState(false);
  const [showEditSheet, setShowEditSheet] = useState(false);
  const [showMenu, setShowMenu] = useState(false);
  const [addingTag, setAddingTag] = useState(false);
  const [newTag, setNewTag] = useState("");
  const [addingTrack, setAddingTrack] = useState(false);
  const [newTrackTitle, setNewTrackTitle] = useState("");
  const [newTrackDuration, setNewTrackDuration] = useState("3:30");

  // Edit modal state
  const [editTitle, setEditTitle] = useState(album.title);
  const [editArtist, setEditArtist] = useState(album.artistName);
  const [editYear, setEditYear] = useState(album.releaseYear ? String(album.releaseYear) : "");
  const [editRating, setEditRating] = useState(album.rating);
  const [editNotes, setEditNotes] = useState(album.notes);
  const [editTags, setEditTags] = useState<string[]>(album.tags);
  const [editDiscovered, setEditDiscovered] = useState(toDateInputValue(album.discoveredAt));
  const [editNewTag, setEditNewTag] = useState("");
  const [quickShelfName, setQuickShelfName] = useState("");

  const palette = paletteForSeed(album.artworkSeed);
  const containingShelves = shelves.filter((s) => s.albumIds.includes(album.id));
  const sortedTracks = [...album.tracks].sort((a, b) => a.number - b.number);
  const totalSeconds = sortedTracks.reduce((acc, t) => acc + t.durationSeconds, 0);
  const favCount = sortedTracks.filter((t) => t.isFavorite).length;

  const metaParts: string[] = [];
  if (album.releaseYear > 0) metaParts.push(String(album.releaseYear));
  if (sortedTracks.length > 0) {
    metaParts.push(`${sortedTracks.length} ${sortedTracks.length === 1 ? "track" : "tracks"}`);
    if (totalSeconds > 0) metaParts.push(formatTotalMinutes(totalSeconds));
  }

  const openEditor = () => {
    setEditTitle(album.title);
    setEditArtist(album.artistName);
    setEditYear(album.releaseYear ? String(album.releaseYear) : "");
    setEditRating(album.rating);
    setEditNotes(album.notes);
    setEditTags(album.tags);
    setEditDiscovered(toDateInputValue(album.discoveredAt));
    setShowEditSheet(true);
    setShowMenu(false);
  };

  const commitInlineTag = async () => {
    const clean = newTag.trim().toLowerCase();
    if (clean && !album.tags.includes(clean)) {
      await onUpdateAlbum(album.id, { tags: [...album.tags, clean] });
    }
    setNewTag("");
    setAddingTag(false);
  };

  const toggleFavoriteTrack = async (track: TrackItem) => {
    const nextTracks = album.tracks.map((t) =>
      t.id === track.id ? { ...t, isFavorite: !t.isFavorite } : t
    );
    await onUpdateAlbum(album.id, { tracks: nextTracks });
  };

  const addManualTrack = async () => {
    const title = newTrackTitle.trim();
    if (!title) return;
    const parts = newTrackDuration.split(":").map((p) => Number.parseInt(p, 10));
    const secs = parts.length === 2 && !Number.isNaN(parts[0]) && !Number.isNaN(parts[1])
      ? parts[0] * 60 + parts[1]
      : 0;
    const nextNumber = (sortedTracks[sortedTracks.length - 1]?.number ?? 0) + 1;
    const track: TrackItem = {
      id: `${Date.now()}-${nextNumber}`,
      number: nextNumber,
      title,
      durationSeconds: secs,
      isFavorite: false,
      spotifyID: null,
      spotifyURI: null,
    };
    await onUpdateAlbum(album.id, { tracks: [...album.tracks, track] });
    setNewTrackTitle("");
    setAddingTrack(false);
  };

  const saveEdit = async () => {
    await onUpdateAlbum(album.id, {
      title: editTitle.trim() || album.title,
      artistName: editArtist.trim() || album.artistName,
      releaseYear: Number.parseInt(editYear, 10) || album.releaseYear,
      rating: editRating,
      notes: editNotes.trim(),
      tags: editTags,
      discoveredAt: new Date(`${editDiscovered}T12:00:00Z`).toISOString(),
    });
    setShowEditSheet(false);
  };

  return (
    <div style={{ position: "relative" }}>
      {/* Cover-tinted ambient glow */}
      <div
        style={{
          position: "absolute",
          top: "-40px",
          left: 0,
          right: 0,
          height: "320px",
          background: `radial-gradient(circle at 50% 42%, ${palette.accent}33, transparent 70%)`,
          pointerEvents: "none",
          zIndex: 0,
        }}
      />

      <div
        className="screen-pad"
        style={{ position: "relative", zIndex: 1, display: "flex", flexDirection: "column", gap: "22px" }}
      >
        {/* Top bar */}
        <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between" }}>
          <button
            type="button"
            className="btn-icon-circle"
            onClick={onBack}
            aria-label="Back"
          >
            <ChevronLeft size={19} />
          </button>

          <div style={{ position: "relative" }}>
            <button
              type="button"
              className="btn-icon-circle"
              onClick={() => setShowMenu((v) => !v)}
              aria-label="Album options"
            >
              <MoreHorizontal size={18} />
            </button>
            {showMenu && (
              <div
                className="paper-card"
                style={{
                  position: "absolute",
                  right: 0,
                  top: "42px",
                  width: "190px",
                  padding: "6px",
                  zIndex: 25,
                  display: "flex",
                  flexDirection: "column",
                  gap: "2px",
                }}
              >
                <button
                  type="button"
                  className="btn-plain"
                  onClick={openEditor}
                  style={{ padding: "9px 10px", textAlign: "left", fontSize: "0.88rem" }}
                >
                  Edit details
                </button>
                <button
                  type="button"
                  className="btn-plain"
                  onClick={() => {
                    setShowShelfSheet(true);
                    setShowMenu(false);
                  }}
                  style={{ padding: "9px 10px", textAlign: "left", fontSize: "0.88rem" }}
                >
                  Manage shelves
                </button>
                <button
                  type="button"
                  className="btn-plain"
                  onClick={() => {
                    setAddingTrack(true);
                    setShowMenu(false);
                  }}
                  style={{ padding: "9px 10px", textAlign: "left", fontSize: "0.88rem" }}
                >
                  Add track
                </button>
                <div style={{ height: "1px", background: "var(--rule)", margin: "4px 0" }} />
                <button
                  type="button"
                  className="btn-plain"
                  onClick={async () => {
                    setShowMenu(false);
                    if (window.confirm(`Remove “${album.title}” from your Crate?`)) {
                      await onDeleteAlbum(album.id);
                    }
                  }}
                  style={{
                    padding: "9px 10px",
                    textAlign: "left",
                    fontSize: "0.88rem",
                    color: "var(--accent)",
                    display: "flex",
                    alignItems: "center",
                    gap: "6px",
                  }}
                >
                  <Trash2 size={14} /> Remove album
                </button>
              </div>
            )}
          </div>
        </div>

        {/* Vinyl sleeve */}
        <VinylSleeve
          title={album.title}
          artist={album.artistName}
          artworkURL={album.artworkURL}
          seed={album.artworkSeed}
        />

        {/* Catalog number, title, artist, metadata */}
        <div style={{ display: "flex", flexDirection: "column", gap: "6px" }}>
          <SectionRuleHeader title={`CRATE ${formatCatalog(album.catalogNumber)}`} />
          <h1 className="serif-display" style={{ marginTop: "2px" }}>
            {album.title}
          </h1>
          <button
            type="button"
            className="btn-plain"
            onClick={() => onOpenArtist(album.artistName)}
            style={{
              display: "inline-flex",
              alignItems: "center",
              gap: "4px",
              alignSelf: "flex-start",
              fontSize: "1.12rem",
            }}
          >
            <span>{album.artistName}</span>
            <ChevronRight size={15} color="var(--ink-tertiary)" />
          </button>
          {metaParts.length > 0 && (
            <div style={{ fontSize: "0.88rem", color: "var(--ink-secondary)" }}>
              {metaParts.join(" · ")}
            </div>
          )}
        </div>

        {/* Actions */}
        <div style={{ display: "flex", gap: "10px", flexWrap: "wrap" }}>
          <button
            type="button"
            className="btn-primary"
            onClick={() => onPlay(album.title, album.artistName, album.spotifyURI)}
          >
            <Play size={14} fill="currentColor" /> Play on Spotify
          </button>
          <button
            type="button"
            className="btn-outline"
            onClick={() => setShowShelfSheet(true)}
          >
            {containingShelves.length === 0
              ? "Add to shelf"
              : `Shelves (${containingShelves.length})`}
          </button>
        </div>

        {/* Sticky rating note + Discovered stamp */}
        <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between", gap: "16px" }}>
          <StickyRatingNote
            rating={album.rating}
            onChange={(next) => onUpdateAlbum(album.id, { rating: next })}
          />

          <button
            type="button"
            className="btn-plain"
            onClick={openEditor}
            style={{ display: "flex", alignItems: "center", gap: "12px", textAlign: "left" }}
          >
            <DiscoveredStamp date={album.discoveredAt} />
            <div>
              <div style={{ fontSize: "0.68rem", color: "var(--ink-tertiary)" }}>Added</div>
              <div style={{ fontSize: "0.78rem", color: "var(--ink-secondary)" }}>
                {formatShortDate(album.addedAt)}
              </div>
            </div>
          </button>
        </div>

        {/* Liner notes */}
        <div style={{ display: "flex", flexDirection: "column", gap: "10px" }}>
          <SectionRuleHeader
            title="Liner Notes"
            trailing={
              <button
                type="button"
                className="btn-plain"
                onClick={openEditor}
                style={{ fontSize: "0.78rem", color: "var(--ink-secondary)" }}
              >
                {album.notes ? "Edit" : "Add note"}
              </button>
            }
          />
          <h2 className="serif-headline">Why I love it</h2>
          {album.notes ? (
            <div
              onClick={openEditor}
              style={{ display: "flex", alignItems: "flex-start", gap: "8px", cursor: "pointer" }}
            >
              <span
                style={{
                  fontFamily: "var(--font-serif), Georgia, serif",
                  fontSize: "2rem",
                  lineHeight: 0.9,
                  color: "var(--accent)",
                  fontWeight: 700,
                }}
              >
                ❝
              </span>
              <p className="serif-note" style={{ margin: 0 }}>
                {album.notes}
              </p>
            </div>
          ) : (
            <button
              type="button"
              className="btn-plain serif-note"
              onClick={openEditor}
              style={{ textAlign: "left", color: "var(--ink-tertiary)" }}
            >
              Write a few words about what this record means to you…
            </button>
          )}
        </div>

        {/* Masking-tape tags */}
        <div style={{ display: "flex", flexWrap: "wrap", gap: "8px", alignItems: "center" }}>
          {album.tags.map((tag) => (
            <TapeTag key={tag} text={tag} />
          ))}
          {addingTag ? (
            <div style={{ display: "inline-flex", gap: "6px", alignItems: "center" }}>
              <input
                className="crate-input"
                style={{ width: "110px", padding: "5px 9px", fontSize: "0.78rem" }}
                placeholder="tag"
                value={newTag}
                onChange={(e) => setNewTag(e.target.value)}
                onKeyDown={(e) => e.key === "Enter" && commitInlineTag()}
                autoFocus
              />
              <button
                type="button"
                className="btn-plain"
                style={{ fontSize: "0.78rem", color: "var(--accent)", fontWeight: 600 }}
                onClick={commitInlineTag}
              >
                Add
              </button>
            </div>
          ) : (
            <button
              type="button"
              onClick={() => setAddingTag(true)}
              style={{
                display: "inline-flex",
                alignItems: "center",
                gap: "4px",
                padding: "5px 10px",
                borderRadius: "999px",
                border: "1px dashed var(--rule)",
                background: "transparent",
                color: "var(--ink-secondary)",
                fontSize: "0.78rem",
                cursor: "pointer",
              }}
            >
              <Plus size={12} /> tag
            </button>
          )}
        </div>

        {/* Track list with dotted leaders */}
        <div style={{ display: "flex", flexDirection: "column", gap: "10px" }}>
          <SectionRuleHeader
            title="Tracks"
            trailing={
              <button
                type="button"
                className="btn-plain"
                onClick={() => setAddingTrack((v) => !v)}
                style={{ fontSize: "0.78rem", color: "var(--ink-secondary)" }}
              >
                {sortedTracks.length === 0 ? "+ Add" : `${favCount} favorite`}
              </button>
            }
          />

          {addingTrack && (
            <div className="paper-card" style={{ padding: "12px", display: "flex", flexDirection: "column", gap: "8px" }}>
              <input
                className="crate-input"
                placeholder="Track title"
                value={newTrackTitle}
                onChange={(e) => setNewTrackTitle(e.target.value)}
              />
              <div style={{ display: "flex", gap: "8px" }}>
                <input
                  className="crate-input"
                  placeholder="Duration (e.g. 3:45)"
                  value={newTrackDuration}
                  onChange={(e) => setNewTrackDuration(e.target.value)}
                />
                <button type="button" className="btn-primary" onClick={addManualTrack}>
                  Add
                </button>
              </div>
            </div>
          )}

          {sortedTracks.length === 0 ? (
            <div style={{ fontSize: "0.88rem", color: "var(--ink-tertiary)" }}>
              No tracks listed yet. Tap “+ Add” to list standout tracks.
            </div>
          ) : (
            <div style={{ display: "flex", flexDirection: "column", gap: "4px" }}>
              {sortedTracks.map((track) => (
                <div key={track.id} className="track-row">
                  <span
                    className="mono-label"
                    style={{ fontSize: "0.74rem", color: "var(--ink-tertiary)", width: "22px", flexShrink: 0 }}
                  >
                    {String(track.number).padStart(2, "0")}
                  </span>
                  <button
                    type="button"
                    className="btn-plain"
                    onClick={() => onPlay(track.title, album.artistName, track.spotifyURI)}
                    style={{
                      fontSize: "0.92rem",
                      fontWeight: track.isFavorite ? 600 : 400,
                      textAlign: "left",
                      overflow: "hidden",
                      textOverflow: "ellipsis",
                      whiteSpace: "nowrap",
                      maxWidth: "62%",
                    }}
                  >
                    {track.title}
                  </button>
                  <span className="dotted-leader" />
                  {track.durationSeconds > 0 && (
                    <span
                      style={{
                        fontSize: "0.85rem",
                        fontVariantNumeric: "tabular-nums",
                        fontWeight: track.isFavorite ? 600 : 400,
                        color: track.isFavorite ? "var(--ink)" : "var(--ink-secondary)",
                        flexShrink: 0,
                      }}
                    >
                      {formatDuration(track.durationSeconds)}
                    </span>
                  )}
                  <button
                    type="button"
                    className="btn-plain"
                    aria-label={track.isFavorite ? `Unfavorite ${track.title}` : `Favorite ${track.title}`}
                    onClick={() => toggleFavoriteTrack(track)}
                    style={{ padding: "2px 0 2px 4px", display: "inline-flex", flexShrink: 0 }}
                  >
                    <Heart
                      size={14}
                      fill={track.isFavorite ? "var(--accent)" : "none"}
                      stroke={track.isFavorite ? "var(--accent)" : "var(--ink-tertiary)"}
                    />
                  </button>
                </div>
              ))}
            </div>
          )}
        </div>
      </div>

      {/* Manage Shelves Sheet */}
      {showShelfSheet && (
        <div className="sheet-backdrop" onClick={() => setShowShelfSheet(false)}>
          <div className="sheet-panel" onClick={(e) => e.stopPropagation()}>
            <div className="sheet-grab" />
            <div style={{ padding: "8px 20px 12px", display: "flex", justifyContent: "space-between", alignItems: "center" }}>
              <h3 className="serif-title2">Shelves</h3>
              <button
                type="button"
                className="btn-plain"
                style={{ color: "var(--accent)", fontWeight: 600 }}
                onClick={() => setShowShelfSheet(false)}
              >
                Done
              </button>
            </div>
            <div className="sheet-scroll">
              {shelves.map((shelf) => {
                const included = shelf.albumIds.includes(album.id);
                return (
                  <button
                    key={shelf.id}
                    type="button"
                    className="btn-plain"
                    onClick={() => onToggleShelf(shelf, album.id)}
                    style={{
                      width: "100%",
                      display: "flex",
                      justifyContent: "space-between",
                      alignItems: "center",
                      padding: "12px 0",
                      borderBottom: "1px solid var(--rule)",
                    }}
                  >
                    <span className="serif-tile">{shelf.name}</span>
                    <span style={{ color: included ? "var(--accent)" : "var(--ink-tertiary)", fontWeight: 600 }}>
                      {included ? "✓ On shelf" : "+ Add"}
                    </span>
                  </button>
                );
              })}

              <div style={{ display: "flex", gap: "8px", marginTop: "14px" }}>
                <input
                  className="crate-input"
                  placeholder="Create a new shelf…"
                  value={quickShelfName}
                  onChange={(e) => setQuickShelfName(e.target.value)}
                />
                <button
                  type="button"
                  className="btn-primary"
                  onClick={async () => {
                    const clean = quickShelfName.trim();
                    if (!clean) return;
                    const created = await onCreateShelf(clean);
                    if (created) {
                      await onToggleShelf(created, album.id);
                    }
                    setQuickShelfName("");
                  }}
                >
                  Create
                </button>
              </div>
            </div>
          </div>
        </div>
      )}

      {/* Edit Album Sheet */}
      {showEditSheet && (
        <div className="sheet-backdrop" onClick={() => setShowEditSheet(false)}>
          <div className="sheet-panel" onClick={(e) => e.stopPropagation()}>
            <div className="sheet-grab" />
            <div style={{ padding: "8px 20px 12px", display: "flex", justifyContent: "space-between", alignItems: "center" }}>
              <button type="button" className="btn-plain" style={{ color: "var(--ink-secondary)" }} onClick={() => setShowEditSheet(false)}>
                Cancel
              </button>
              <h3 className="serif-headline">Edit Album</h3>
              <button type="button" className="btn-plain" style={{ color: "var(--accent)", fontWeight: 600 }} onClick={saveEdit}>
                Save
              </button>
            </div>
            <div className="sheet-scroll" style={{ display: "flex", flexDirection: "column", gap: "14px" }}>
              <input className="crate-input" placeholder="Title" value={editTitle} onChange={(e) => setEditTitle(e.target.value)} />
              <input className="crate-input" placeholder="Artist" value={editArtist} onChange={(e) => setEditArtist(e.target.value)} />
              <input className="crate-input" placeholder="Release year" inputMode="numeric" value={editYear} onChange={(e) => setEditYear(e.target.value)} />

              <div>
                <div className="small-caps-label" style={{ marginBottom: "6px" }}>Rating</div>
                <InteractiveStars rating={editRating} onChange={setEditRating} />
              </div>

              <div>
                <div className="small-caps-label" style={{ marginBottom: "6px" }}>Why I love it</div>
                <textarea className="crate-textarea" value={editNotes} onChange={(e) => setEditNotes(e.target.value)} />
              </div>

              <div>
                <div className="small-caps-label" style={{ marginBottom: "8px" }}>Tags</div>
                <div style={{ display: "flex", flexWrap: "wrap", gap: "8px", marginBottom: "8px" }}>
                  {editTags.map((t) => (
                    <TapeTag
                      key={t}
                      text={t}
                      removable
                      onClick={() => setEditTags(editTags.filter((x) => x !== t))}
                    />
                  ))}
                </div>
                <div style={{ display: "flex", gap: "8px" }}>
                  <input
                    className="crate-input"
                    placeholder="Add tag"
                    value={editNewTag}
                    onChange={(e) => setEditNewTag(e.target.value)}
                    onKeyDown={(e) => {
                      if (e.key === "Enter") {
                        const clean = editNewTag.trim().toLowerCase();
                        if (clean && !editTags.includes(clean)) setEditTags([...editTags, clean]);
                        setEditNewTag("");
                      }
                    }}
                  />
                  <button
                    type="button"
                    className="btn-outline"
                    onClick={() => {
                      const clean = editNewTag.trim().toLowerCase();
                      if (clean && !editTags.includes(clean)) setEditTags([...editTags, clean]);
                      setEditNewTag("");
                    }}
                  >
                    Add
                  </button>
                </div>
              </div>

              <label style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                <span className="small-caps-label">Discovered</span>
                <input
                  type="date"
                  className="crate-input"
                  style={{ width: "auto" }}
                  value={editDiscovered}
                  onChange={(e) => setEditDiscovered(e.target.value)}
                />
              </label>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
