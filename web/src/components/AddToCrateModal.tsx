"use client";

import React, { useMemo, useState } from "react";
import { Calendar, CheckCircle2, Circle, Plus, Radio, X } from "lucide-react";
import {
  normalizeTags,
  type AddItemDraft,
  type AlbumItem,
  type ArtistItem,
  type CrateItemKind,
  type ShelfItem,
  type SongItem,
} from "@/lib/types";
import { toDateInputValue } from "@/lib/format";
import { ArtistPortrait, CoverArtwork, InteractiveStars, TapeTag } from "./EditorialUI";

export function AddToCrateModal({
  draft,
  shelves,
  existingAlbums,
  existingArtists,
  existingSongs,
  allTags,
  onClose,
  onCreateShelf,
  onSaveAlbum,
  onSaveArtist,
  onSaveSong,
}: {
  draft: AddItemDraft;
  shelves: ShelfItem[];
  existingAlbums: AlbumItem[];
  existingArtists: ArtistItem[];
  existingSongs: SongItem[];
  allTags: string[];
  onClose: () => void;
  onCreateShelf: (name: string) => Promise<ShelfItem | null>;
  onSaveAlbum: (payload: {
    title: string;
    artistName: string;
    releaseYear: number;
    artworkURL?: string | null;
    artworkSeed: string;
    spotifyID?: string | null;
    spotifyURI?: string | null;
    rating: number;
    notes: string;
    tags: string[];
    discoveredAt: string;
    shelfIds: string[];
    tracks: AddItemDraft["tracks"];
  }) => Promise<void>;
  onSaveArtist: (payload: {
    name: string;
    imageURL?: string | null;
    artworkSeed: string;
    spotifyID?: string | null;
    spotifyURI?: string | null;
    rating: number;
    notes: string;
    tags: string[];
    discoveredAt: string;
  }) => Promise<void>;
  onSaveSong: (payload: {
    title: string;
    artistName: string;
    albumTitle: string;
    releaseYear: number;
    durationSeconds: number;
    artworkURL?: string | null;
    artworkSeed: string;
    spotifyID?: string | null;
    spotifyURI?: string | null;
    rating: number;
    notes: string;
    tags: string[];
    discoveredAt: string;
  }) => Promise<void>;
}) {
  const [kind, setKind] = useState<CrateItemKind>(draft.initialKind);
  const [albumTitle, setAlbumTitle] = useState(draft.albumTitle);
  const [artistName, setArtistName] = useState(draft.artistName);
  const [songTitle, setSongTitle] = useState(draft.songTitle);
  const [yearText, setYearText] = useState(draft.releaseYear > 0 ? String(draft.releaseYear) : "");
  const [rating, setRating] = useState(0);
  const [notes, setNotes] = useState("");
  const [selectedTags, setSelectedTags] = useState<string[]>([]);
  const [selectedShelfIds, setSelectedShelfIds] = useState<string[]>([]);
  const [discoveredDate, setDiscoveredDate] = useState(toDateInputValue(new Date().toISOString()));
  const [addingTag, setAddingTag] = useState(false);
  const [newTag, setNewTag] = useState("");
  const [addingShelf, setAddingShelf] = useState(false);
  const [newShelfName, setNewShelfName] = useState("");
  const [saving, setSaving] = useState(false);

  const isManual = !draft.spotifyID && !draft.albumTitle && !draft.artistName && !draft.songTitle;

  const primaryTitle =
    kind === "album"
      ? albumTitle || songTitle
      : kind === "artist"
        ? artistName
        : songTitle || albumTitle;

  const canSave =
    kind === "artist"
      ? artistName.trim().length > 0
      : primaryTitle.trim().length > 0 && artistName.trim().length > 0;

  const suggestedTags = useMemo(() => {
    const defaults = ["late night", "road trip", "sunday morning", "winter", "walking"];
    return normalizeTags([...selectedTags, ...allTags, ...defaults]).slice(0, 8);
  }, [selectedTags, allTags]);

  const isAlreadySaved = useMemo(() => {
    if (kind === "album") {
      const sid = draft.spotifyAlbumID || draft.spotifyID;
      return existingAlbums.some(
        (a) =>
          (sid && a.spotifyID && sid === a.spotifyID) ||
          (a.title.toLowerCase() === primaryTitle.trim().toLowerCase() &&
            a.artistName.toLowerCase() === artistName.trim().toLowerCase())
      );
    }
    if (kind === "artist") {
      return existingArtists.some(
        (a) =>
          (draft.spotifyArtistID && a.spotifyID && draft.spotifyArtistID === a.spotifyID) ||
          a.name.toLowerCase() === artistName.trim().toLowerCase()
      );
    }
    return existingSongs.some(
      (s) =>
        (draft.spotifyID && s.spotifyID && draft.spotifyID === s.spotifyID) ||
        (s.title.toLowerCase() === primaryTitle.trim().toLowerCase() &&
          s.artistName.toLowerCase() === artistName.trim().toLowerCase())
    );
  }, [kind, draft, existingAlbums, existingArtists, existingSongs, primaryTitle, artistName]);

  const handleAddTag = () => {
    const clean = newTag.trim().toLowerCase();
    if (clean && !selectedTags.includes(clean)) {
      setSelectedTags([...selectedTags, clean]);
    }
    setNewTag("");
    setAddingTag(false);
  };

  const handleCreateShelf = async () => {
    const clean = newShelfName.trim();
    if (!clean) return;
    const created = await onCreateShelf(clean);
    if (created) {
      setSelectedShelfIds((prev) => [...prev, created.id]);
    }
    setNewShelfName("");
    setAddingShelf(false);
  };

  const handleSave = async () => {
    if (!canSave || saving) return;
    setSaving(true);
    try {
      const isoDiscovered = new Date(`${discoveredDate}T12:00:00Z`).toISOString();
      const year = Number.parseInt(yearText, 10) || draft.releaseYear || 0;

      if (kind === "album") {
        const resolvedId = draft.spotifyAlbumID || draft.spotifyID || null;
        const resolvedUri = draft.spotifyAlbumID
          ? `spotify:album:${draft.spotifyAlbumID}`
          : draft.spotifyURI || null;
        await onSaveAlbum({
          title: primaryTitle,
          artistName,
          releaseYear: year,
          artworkURL: draft.artworkURL,
          artworkSeed: draft.artworkSeed,
          spotifyID: resolvedId,
          spotifyURI: resolvedUri,
          rating,
          notes,
          tags: selectedTags,
          discoveredAt: isoDiscovered,
          shelfIds: selectedShelfIds,
          tracks: draft.tracks,
        });
      } else if (kind === "artist") {
        await onSaveArtist({
          name: artistName,
          imageURL: draft.artistImageURL ?? null,
          artworkSeed: draft.artworkSeed,
          spotifyID: draft.spotifyArtistID ?? null,
          spotifyURI: draft.spotifyArtistID ? `spotify:artist:${draft.spotifyArtistID}` : null,
          rating,
          notes,
          tags: selectedTags,
          discoveredAt: isoDiscovered,
        });
      } else {
        await onSaveSong({
          title: primaryTitle,
          artistName,
          albumTitle,
          releaseYear: year,
          durationSeconds: draft.durationSeconds,
          artworkURL: draft.artworkURL,
          artworkSeed: draft.artworkSeed,
          spotifyID: draft.spotifyID,
          spotifyURI: draft.spotifyURI,
          rating,
          notes,
          tags: selectedTags,
          discoveredAt: isoDiscovered,
        });
      }
      onClose();
    } finally {
      setSaving(false);
    }
  };

  return (
    <div className="sheet-backdrop" onClick={onClose}>
      <div className="sheet-panel" onClick={(e) => e.stopPropagation()}>
        <div className="sheet-grab" />
        <div
          style={{
            display: "flex",
            alignItems: "center",
            justifyContent: "space-between",
            padding: "8px 20px 12px",
          }}
        >
          <h2 className="serif-title">Add to Crate</h2>
          <button
            type="button"
            className="btn-icon-circle"
            onClick={onClose}
            aria-label="Close"
            style={{ width: "30px", height: "30px", background: "var(--paper-sunken)", border: "none" }}
          >
            <X size={15} />
          </button>
        </div>

        <div className="sheet-scroll" style={{ display: "flex", flexDirection: "column", gap: "18px" }}>
          {isManual ? (
            <div style={{ display: "flex", flexDirection: "column", gap: "10px" }}>
              {kind === "album" && (
                <>
                  <input
                    className="crate-input"
                    placeholder="Album title"
                    value={albumTitle}
                    onChange={(e) => setAlbumTitle(e.target.value)}
                  />
                  <input
                    className="crate-input"
                    placeholder="Artist"
                    value={artistName}
                    onChange={(e) => setArtistName(e.target.value)}
                  />
                  <input
                    className="crate-input"
                    placeholder="Release year (optional)"
                    inputMode="numeric"
                    value={yearText}
                    onChange={(e) => setYearText(e.target.value)}
                  />
                </>
              )}
              {kind === "artist" && (
                <input
                  className="crate-input"
                  placeholder="Artist name"
                  value={artistName}
                  onChange={(e) => setArtistName(e.target.value)}
                />
              )}
              {kind === "song" && (
                <>
                  <input
                    className="crate-input"
                    placeholder="Song title"
                    value={songTitle}
                    onChange={(e) => setSongTitle(e.target.value)}
                  />
                  <input
                    className="crate-input"
                    placeholder="Artist"
                    value={artistName}
                    onChange={(e) => setArtistName(e.target.value)}
                  />
                  <input
                    className="crate-input"
                    placeholder="Album (optional)"
                    value={albumTitle}
                    onChange={(e) => setAlbumTitle(e.target.value)}
                  />
                </>
              )}
            </div>
          ) : (
            <div
              className="paper-card"
              style={{ display: "flex", alignItems: "center", gap: "12px", padding: "12px" }}
            >
              {kind === "artist" ? (
                <ArtistPortrait
                  name={artistName}
                  imageURL={draft.artistImageURL}
                  seed={draft.artworkSeed}
                  size={54}
                />
              ) : (
                <CoverArtwork
                  title={primaryTitle}
                  artist={artistName}
                  artworkURL={draft.artworkURL}
                  seed={draft.artworkSeed}
                  size={54}
                  radius={6}
                />
              )}
              <div style={{ minWidth: 0, flex: 1 }}>
                <div
                  className="serif-tile"
                  style={{ whiteSpace: "nowrap", overflow: "hidden", textOverflow: "ellipsis" }}
                >
                  {primaryTitle || artistName}
                </div>
                {kind !== "artist" && (
                  <div
                    style={{
                      fontSize: "0.85rem",
                      color: "var(--ink-secondary)",
                      whiteSpace: "nowrap",
                      overflow: "hidden",
                      textOverflow: "ellipsis",
                    }}
                  >
                    {artistName}
                  </div>
                )}
                <div
                  style={{
                    display: "flex",
                    alignItems: "center",
                    gap: "5px",
                    fontSize: "0.75rem",
                    color: "var(--ink-tertiary)",
                    marginTop: "2px",
                  }}
                >
                  <Radio size={11} />
                  <span>{draft.sourceLabel}</span>
                </div>
              </div>
            </div>
          )}

          {isAlreadySaved && (
            <div
              style={{
                background: "color-mix(in srgb, var(--tape) 48%, transparent)",
                padding: "9px 12px",
                borderRadius: "8px",
                fontSize: "0.78rem",
                color: "var(--ink-secondary)",
              }}
            >
              Already in your Crate — saving will add another copy.
            </div>
          )}

          <div className="segmented" role="tablist">
            {(["album", "artist", "song"] as CrateItemKind[]).map((k) => (
              <button
                key={k}
                type="button"
                className={`segmented-btn ${kind === k ? "active" : ""}`}
                onClick={() => setKind(k)}
              >
                {k.charAt(0).toUpperCase() + k.slice(1)}
              </button>
            ))}
          </div>

          <div style={{ display: "flex", flexDirection: "column", gap: "8px" }}>
            <span className="small-caps-label">Rating</span>
            <InteractiveStars rating={rating} onChange={setRating} size={24} />
          </div>

          <div style={{ display: "flex", flexDirection: "column", gap: "8px" }}>
            <span className="small-caps-label">Notes</span>
            <textarea
              className="crate-textarea"
              placeholder="Why I love it… (optional)"
              value={notes}
              onChange={(e) => setNotes(e.target.value)}
            />
          </div>

          <div style={{ display: "flex", flexDirection: "column", gap: "10px" }}>
            <span className="small-caps-label">Tags</span>
            <div style={{ display: "flex", flexWrap: "wrap", gap: "8px", alignItems: "center" }}>
              {suggestedTags.map((tag) => {
                const active = selectedTags.includes(tag);
                return (
                  <TapeTag
                    key={tag}
                    text={tag}
                    selected={active}
                    onClick={() =>
                      setSelectedTags(
                        active ? selectedTags.filter((t) => t !== tag) : [...selectedTags, tag]
                      )
                    }
                  />
                );
              })}

              {addingTag ? (
                <div style={{ display: "inline-flex", gap: "6px", alignItems: "center" }}>
                  <input
                    className="crate-input"
                    style={{ width: "110px", padding: "5px 9px", fontSize: "0.78rem" }}
                    placeholder="tag"
                    value={newTag}
                    onChange={(e) => setNewTag(e.target.value)}
                    onKeyDown={(e) => e.key === "Enter" && handleAddTag()}
                    autoFocus
                  />
                  <button
                    type="button"
                    className="btn-plain"
                    style={{ fontSize: "0.78rem", color: "var(--accent)", fontWeight: 600 }}
                    onClick={handleAddTag}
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
                    padding: "5px 11px",
                    borderRadius: "999px",
                    border: "1px dashed var(--rule)",
                    background: "transparent",
                    color: "var(--ink-secondary)",
                    fontSize: "0.78rem",
                    cursor: "pointer",
                  }}
                >
                  <Plus size={12} /> new tag
                </button>
              )}
            </div>
          </div>

          {kind === "album" && (
            <div style={{ display: "flex", flexDirection: "column", gap: "6px" }}>
              <span className="small-caps-label">Shelves</span>
              <div>
                {shelves.map((shelf) => {
                  const checked = selectedShelfIds.includes(shelf.id);
                  return (
                    <button
                      key={shelf.id}
                      type="button"
                      className="btn-plain"
                      onClick={() =>
                        setSelectedShelfIds(
                          checked
                            ? selectedShelfIds.filter((id) => id !== shelf.id)
                            : [...selectedShelfIds, shelf.id]
                        )
                      }
                      style={{
                        display: "flex",
                        alignItems: "center",
                        gap: "10px",
                        width: "100%",
                        padding: "10px 0",
                        borderBottom: "1px solid var(--rule)",
                        textAlign: "left",
                      }}
                    >
                      {checked ? (
                        <CheckCircle2 size={19} color="var(--accent)" />
                      ) : (
                        <Circle size={19} color="var(--ink-tertiary)" />
                      )}
                      <span style={{ fontSize: "0.92rem" }}>{shelf.name}</span>
                    </button>
                  );
                })}

                {addingShelf ? (
                  <div style={{ display: "flex", gap: "8px", paddingTop: "10px" }}>
                    <input
                      className="crate-input"
                      placeholder="Shelf name"
                      value={newShelfName}
                      onChange={(e) => setNewShelfName(e.target.value)}
                      onKeyDown={(e) => e.key === "Enter" && handleCreateShelf()}
                      autoFocus
                    />
                    <button
                      type="button"
                      className="btn-outline"
                      onClick={handleCreateShelf}
                    >
                      Create
                    </button>
                  </div>
                ) : (
                  <button
                    type="button"
                    className="btn-plain"
                    onClick={() => setAddingShelf(true)}
                    style={{
                      display: "flex",
                      alignItems: "center",
                      gap: "10px",
                      padding: "10px 0",
                      color: "var(--accent)",
                      fontSize: "0.9rem",
                      fontWeight: 500,
                    }}
                  >
                    <Plus size={18} /> New shelf
                  </button>
                )}
              </div>
            </div>
          )}

          <label
            className="paper-card"
            style={{
              display: "flex",
              alignItems: "center",
              justifyContent: "space-between",
              padding: "10px 12px",
              gap: "10px",
            }}
          >
            <span style={{ display: "inline-flex", alignItems: "center", gap: "8px", fontSize: "0.9rem" }}>
              <Calendar size={16} color="var(--ink-secondary)" />
              Discovered
            </span>
            <input
              type="date"
              value={discoveredDate}
              onChange={(e) => setDiscoveredDate(e.target.value)}
              style={{
                border: "none",
                background: "transparent",
                color: "var(--ink)",
                font: "inherit",
                fontSize: "0.88rem",
              }}
            />
          </label>
        </div>

        <div
          style={{
            borderTop: "1px solid var(--rule)",
            padding: "12px 20px",
            background: "var(--paper)",
          }}
        >
          <button
            type="button"
            className="btn-primary"
            style={{ width: "100%", borderRadius: "12px", padding: "13px" }}
            disabled={!canSave || saving}
            onClick={handleSave}
          >
            {saving ? "Saving…" : "Save to Crate"}
          </button>
        </div>
      </div>
    </div>
  );
}
